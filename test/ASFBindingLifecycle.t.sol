// SPDX-License-Identifier: CC0-1.0
pragma solidity ^0.8.20;

import {ASFBase} from "./ASFBase.t.sol";
import {ASFTypes as T} from "asf/ASFTypes.sol";
import {ASFErrors} from "asf/ASFErrors.sol";
import {IASFBindingRegistry} from "asf/interfaces/IASFBindingRegistry.sol";
import {NotARegistry} from "./mocks/ToggleSpecRegistry.sol";
import {Vm} from "forge-std/Vm.sol";

/// Test group 2 — Safety Binding creation and lifecycle: attributable adopter, pinned version,
/// no re-creation, validity, interveners, derived bindings, state machine.
contract ASFBindingLifecycleTest is ASFBase {
    // ---------------------------------------------------------------------------- creation

    function test_adopter_is_msg_sender_and_record_is_complete() public {
        T.BindingInput memory i = input(keccak256("b1"));
        bytes32 expected = reg.computeBindingId(user, i);
        vm.prank(user);
        vm.expectEmit(true, true, true, true, address(reg));
        emit IASFBindingRegistry.BindingCreated(expected, user, subjectAgent, scopeWallet, address(specs), specId, 1, HASH1, bytes32(0));
        bytes32 id = reg.adopt(i);
        assertEq(id, expected);
        T.Binding memory b = reg.bindingOf(id);
        assertEq(b.adopter, user, "the adopter is the calling account, never a parameter");
        assertEq(b.subjectKey, subjectAgent);
        assertEq(b.scopeKey, scopeWallet);
        assertEq(b.specRegistry, address(specs));
        assertEq(b.specId, specId);
        assertEq(b.version, 1);
        assertEq(b.contentHash, HASH1);
        assertEq(b.paramsHash, keccak256("params"));
        assertEq(b.paramsLocator, "ipfs://binding-params");
        assertEq(b.authorityRef, keccak256("erc7715:permission:0x01"));
        assertEq(b.enforcement, T.ENFORCED_ACCOUNT | T.ENFORCED_CONTRACT);
        assertEq(b.createdAt, uint64(block.timestamp));
        assertEq(uint8(b.state), uint8(T.BindingState.Active));
        assertEq(b.restrictions, 0);
        assertEq(b.responseRef, bytes32(0));
        assertEq(b.depth, 0);
        // indexed under (subject, adopter) and (scope, adopter)
        assertEq(reg.countBySubject(subjectAgent, user), 1);
        assertEq(reg.bindingsBySubject(subjectAgent, user, 0, 10)[0], id);
        assertEq(reg.countByScope(scopeWallet, user), 1);
        assertEq(reg.bindingsByScope(scopeWallet, user, 0, 0)[0], id);
        // the same declaration by a third party is a different record under a different adopter key
        assertEq(reg.countBySubject(subjectAgent, rando), 0);
        bytes32 other = adoptAs(rando, i);
        assertTrue(other != id, "a stranger cannot produce the principal's binding id");
        assertEq(reg.bindingOf(other).adopter, rando);
        assertEq(reg.countBySubject(subjectAgent, user), 1, "the principal's index is untouched");
    }

    function test_N08_spec_registry_without_interface_reverts() public {
        T.BindingInput memory i = input(keccak256("b"));
        i.specRegistry = address(new NotARegistry());
        vm.prank(user);
        vm.expectRevert(ASFErrors.SpecRegistryNotSupported.selector);
        reg.adopt(i);
        i.specRegistry = address(0xDEAD); // no code at all
        vm.prank(user);
        vm.expectRevert(ASFErrors.SpecRegistryNotSupported.selector);
        reg.adopt(i);
    }

    function test_N09_unknown_version_reverts() public {
        T.BindingInput memory i = input(keccak256("b"));
        i.version = 2;
        vm.prank(user);
        vm.expectRevert(ASFErrors.UnknownVersion.selector);
        reg.adopt(i);
        i.version = 1;
        i.specId = keccak256("ghost");
        vm.prank(user);
        vm.expectRevert(ASFErrors.UnknownVersion.selector);
        reg.adopt(i);
    }

    function test_N10_content_hash_mismatch_reverts() public {
        T.BindingInput memory i = input(keccak256("b"));
        i.contentHash = HASH2;
        vm.prank(user);
        vm.expectRevert(ASFErrors.ContentHashMismatch.selector);
        reg.adopt(i);
        i.contentHash = bytes32(0);
        vm.prank(user);
        vm.expectRevert(ASFErrors.ContentHashMismatch.selector);
        reg.adopt(i);
    }

    function test_N11_no_re_creation_even_after_termination() public {
        T.BindingInput memory i = input(keccak256("b"));
        bytes32 id = adoptAs(user, i);
        vm.prank(user);
        vm.expectRevert(ASFErrors.BindingExists.selector);
        reg.adopt(i);
        vm.prank(user);
        reg.suspend(id, T.RESTRICT_FULL_STOP, bytes32(0), bytes32(0));
        vm.prank(user);
        vm.expectRevert(ASFErrors.BindingExists.selector);
        reg.adopt(i);
        vm.prank(user);
        reg.terminate(id, bytes32(0));
        vm.prank(user);
        vm.expectRevert(ASFErrors.BindingExists.selector);
        reg.adopt(i); // a terminated record is never reset; a fresh adoption needs a fresh salt
        i.salt = keccak256("b2");
        assertTrue(adoptAs(user, i) != id);
    }

    function test_N12_malformed_validity_reverts() public {
        T.BindingInput memory i = input(keccak256("b"));
        i.validUntil = uint64(block.timestamp); // exclusive end at creation = already expired
        vm.prank(user);
        vm.expectRevert(ASFErrors.InvalidValidity.selector);
        reg.adopt(i);
        i.validUntil = uint64(block.timestamp - 1);
        vm.prank(user);
        vm.expectRevert(ASFErrors.InvalidValidity.selector);
        reg.adopt(i);
        i.validFrom = uint64(block.timestamp + 20 days);
        i.validUntil = uint64(block.timestamp + 10 days);
        vm.prank(user);
        vm.expectRevert(ASFErrors.InvalidValidity.selector);
        reg.adopt(i);
    }

    function test_backdated_validFrom_is_recorded_but_adoption_starts_at_creation() public {
        T.BindingInput memory i = input(keccak256("b"));
        i.validFrom = uint64(block.timestamp - 30 days);
        bytes32 id = adoptAs(user, i);
        T.Binding memory b = reg.bindingOf(id);
        assertEq(b.validFrom, uint64(block.timestamp - 30 days), "the declaration is kept as made");
        assertEq(b.createdAt, uint64(block.timestamp), "but the adoption exists only from here");
    }

    function test_N13_intervener_rules() public {
        T.BindingInput memory i = input(keccak256("b"));
        // zero account
        i = withGuardian(i, T.RIGHT_SUSPEND);
        i.interveners[0].account = address(0);
        vm.prank(user);
        vm.expectRevert(ASFErrors.ZeroIntervener.selector);
        reg.adopt(i);
        // the adopter listed as its own intervener
        i.interveners[0].account = user;
        vm.prank(user);
        vm.expectRevert(ASFErrors.DuplicateIntervener.selector);
        reg.adopt(i);
        // rights out of range
        i.interveners[0].account = guardian;
        i.interveners[0].rights = 0;
        vm.prank(user);
        vm.expectRevert(ASFErrors.InvalidRights.selector);
        reg.adopt(i);
        i.interveners[0].rights = 8;
        vm.prank(user);
        vm.expectRevert(ASFErrors.InvalidRights.selector);
        reg.adopt(i);
        // duplicate account
        T.Intervener[] memory two = new T.Intervener[](2);
        two[0] = T.Intervener(guardian, T.RIGHT_SUSPEND);
        two[1] = T.Intervener(guardian, T.RIGHT_TERMINATE);
        i.interveners = two;
        vm.prank(user);
        vm.expectRevert(ASFErrors.DuplicateIntervener.selector);
        reg.adopt(i);
        // too many
        T.Intervener[] memory many = new T.Intervener[](17);
        for (uint256 k = 0; k < 17; k++) many[k] = T.Intervener(address(uint160(0x1000 + k)), T.RIGHT_SUSPEND);
        i.interveners = many;
        vm.prank(user);
        vm.expectRevert(ASFErrors.TooManyInterveners.selector);
        reg.adopt(i);
    }

    // ---------------------------------------------------------------------------- lifecycle

    function test_state_machine_happy_path_with_events() public {
        bytes32 id = adoptAs(user, input(keccak256("b")));
        vm.prank(user);
        vm.expectEmit(true, false, false, true, address(reg));
        emit IASFBindingRegistry.BindingStateChanged(id, T.BindingState.Active, T.BindingState.Suspended, T.RESTRICT_NO_NEW_RISK, keccak256("response-1"), user, keccak256("incident-1"));
        reg.suspend(id, T.RESTRICT_NO_NEW_RISK, keccak256("response-1"), keccak256("incident-1"));
        T.Binding memory b = reg.bindingOf(id);
        assertEq(uint8(b.state), uint8(T.BindingState.Suspended));
        assertEq(b.restrictions, T.RESTRICT_NO_NEW_RISK);
        assertEq(b.responseRef, keccak256("response-1"));
        assertEq(b.suspendedBy, user);

        vm.warp(block.timestamp + 1 hours);
        vm.prank(user);
        reg.resume(id, keccak256("resolved"));
        b = reg.bindingOf(id);
        assertEq(uint8(b.state), uint8(T.BindingState.Active));
        assertEq(b.restrictions, 0, "resume clears the response requirements");
        assertEq(b.responseRef, bytes32(0));
        assertEq(b.suspendedBy, address(0));
        assertEq(b.stateChangedAt, uint64(block.timestamp));

        vm.prank(user);
        reg.terminate(id, keccak256("done"));
        b = reg.bindingOf(id);
        assertEq(uint8(b.state), uint8(T.BindingState.Terminated));
        // the record survives termination: history is kept, only the adoption ended
        assertEq(b.adopter, user);
        assertEq(reg.countBySubject(subjectAgent, user), 1);
    }

    function test_N14_suspend_requires_a_non_empty_in_range_response_set() public {
        bytes32 id = adoptAs(user, input(keccak256("b")));
        vm.prank(user);
        vm.expectRevert(ASFErrors.InvalidRestriction.selector);
        reg.suspend(id, 0, bytes32(0), bytes32(0));
        vm.prank(user);
        vm.expectRevert(ASFErrors.InvalidRestriction.selector);
        reg.suspend(id, 32, bytes32(0), bytes32(0));
        // several response requirements combine in one suspension
        vm.prank(user);
        reg.suspend(id, T.RESTRICT_NO_NEW_RISK | T.RESTRICT_DERISK_ONLY | T.RESTRICT_ESSENTIAL_ONLY, keccak256("resp"), bytes32(0));
        T.Binding memory b = reg.bindingOf(id);
        assertEq(b.restrictions, T.RESTRICT_NO_NEW_RISK | T.RESTRICT_DERISK_ONLY | T.RESTRICT_ESSENTIAL_ONLY);
        assertEq(b.responseRef, keccak256("resp"));
    }

    function test_N15_strangers_cannot_transition() public {
        bytes32 id = adoptAs(user, input(keccak256("b")));
        vm.startPrank(rando);
        vm.expectRevert(ASFErrors.NotAuthorized.selector);
        reg.suspend(id, T.RESTRICT_FULL_STOP, bytes32(0), bytes32(0));
        vm.expectRevert(ASFErrors.NotAuthorized.selector);
        reg.terminate(id, bytes32(0));
        vm.expectRevert(ASFErrors.NotAdopter.selector);
        reg.setParamsLocator(id, "ar://hijack");
        vm.stopPrank();
        assertEq(reg.rightsOf(id, rando), 0);
        assertEq(reg.rightsOf(id, user), T.RIGHT_ALL);
    }

    function test_N16_intervener_rights_are_exactly_the_granted_ones() public {
        bytes32 id = adoptAs(user, withGuardian(input(keccak256("b")), T.RIGHT_SUSPEND));
        assertEq(reg.rightsOf(id, guardian), T.RIGHT_SUSPEND);
        assertEq(reg.intervenersOf(id).length, 1);
        vm.prank(guardian);
        reg.suspend(id, T.RESTRICT_DERISK_ONLY, bytes32(0), keccak256("alert"));
        // a suspend-only guardian can neither resume nor terminate
        vm.prank(guardian);
        vm.expectRevert(ASFErrors.NotAuthorized.selector);
        reg.resume(id, bytes32(0));
        vm.prank(guardian);
        vm.expectRevert(ASFErrors.NotAuthorized.selector);
        reg.terminate(id, bytes32(0));
        // the guardian's suspension is not the adopter's to lift: the adopter can only terminate
        assertEq(reg.bindingOf(id).suspendedBy, guardian);
        vm.prank(user);
        vm.expectRevert(ASFErrors.NotAuthorized.selector);
        reg.resume(id, bytes32(0));
        vm.prank(user);
        reg.terminate(id, keccak256("replaced"));
        assertEq(uint8(reg.bindingOf(id).state), uint8(T.BindingState.Terminated));
        // the terminated record keeps the stop it carried
        assertEq(reg.bindingOf(id).suspendedBy, guardian);
        assertEq(reg.bindingOf(id).restrictions, T.RESTRICT_DERISK_ONLY);
    }

    function test_N49_an_interveners_suspension_is_lifted_only_by_an_intervener_holding_the_right() public {
        // guardian may only suspend; the executor of a collective decision may suspend, resume and terminate
        T.BindingInput memory i = input(keccak256("b"));
        T.Intervener[] memory iv = new T.Intervener[](2);
        iv[0] = T.Intervener({account: guardian, rights: T.RIGHT_SUSPEND});
        iv[1] = T.Intervener({account: rando, rights: T.RIGHT_ALL});
        i.interveners = iv;
        bytes32 id = adoptAs(user, i);

        // guardian suspends: the adopter cannot resume, the executor can
        vm.prank(guardian);
        reg.suspend(id, T.RESTRICT_NO_NEW_RISK, keccak256("resp"), keccak256("alert"));
        assertEq(reg.bindingOf(id).suspendedBy, guardian);
        vm.prank(user);
        vm.expectRevert(ASFErrors.NotAuthorized.selector);
        reg.resume(id, bytes32(0));
        vm.prank(rando);
        reg.resume(id, keccak256("decision"));
        assertEq(uint8(reg.bindingOf(id).state), uint8(T.BindingState.Active));
        assertEq(reg.bindingOf(id).suspendedBy, address(0));

        // the adopter's own suspension: the adopter may lift it, and so may an intervener with the right
        vm.prank(user);
        reg.suspend(id, T.RESTRICT_SHRINK, bytes32(0), bytes32(0));
        assertEq(reg.bindingOf(id).suspendedBy, user);
        vm.prank(user);
        reg.resume(id, bytes32(0));
        vm.prank(user);
        reg.suspend(id, T.RESTRICT_SHRINK, bytes32(0), bytes32(0));
        vm.prank(rando);
        reg.resume(id, bytes32(0));
        assertEq(uint8(reg.bindingOf(id).state), uint8(T.BindingState.Active));

        // the executor's suspension: the adopter cannot lift it either; the executor can; a suspend-only
        // guardian still cannot
        vm.prank(rando);
        reg.suspend(id, T.RESTRICT_FULL_STOP, bytes32(0), bytes32(0));
        vm.prank(user);
        vm.expectRevert(ASFErrors.NotAuthorized.selector);
        reg.resume(id, bytes32(0));
        vm.prank(guardian);
        vm.expectRevert(ASFErrors.NotAuthorized.selector);
        reg.resume(id, bytes32(0));
        vm.prank(rando);
        reg.resume(id, bytes32(0));
    }

    function test_N17_invalid_transitions_revert() public {
        bytes32 id = adoptAs(user, input(keccak256("b")));
        vm.startPrank(user);
        vm.expectRevert(ASFErrors.InvalidState.selector);
        reg.resume(id, bytes32(0)); // not suspended
        reg.suspend(id, T.RESTRICT_SHRINK, bytes32(0), bytes32(0));
        // a suspension of a suspended record is not an invalid transition: the adopter's adds to its share (N88)
        reg.suspend(id, T.RESTRICT_NO_NEW_RISK, bytes32(0), bytes32(0));
        assertEq(reg.bindingOf(id).restrictions, T.RESTRICT_SHRINK | T.RESTRICT_NO_NEW_RISK);
        reg.terminate(id, bytes32(0));
        vm.expectRevert(ASFErrors.InvalidState.selector);
        reg.suspend(id, T.RESTRICT_SHRINK, bytes32(0), bytes32(0));
        vm.expectRevert(ASFErrors.InvalidState.selector);
        reg.resume(id, bytes32(0));
        vm.expectRevert(ASFErrors.InvalidState.selector);
        reg.terminate(id, bytes32(0));
        vm.expectRevert(ASFErrors.InvalidState.selector);
        reg.setParamsLocator(id, "ar://late");
        vm.stopPrank();
    }

    function test_N18_unknown_binding_reverts() public {
        bytes32 ghost = keccak256("ghost");
        vm.expectRevert(ASFErrors.UnknownBinding.selector);
        reg.bindingOf(ghost);
        vm.expectRevert(ASFErrors.UnknownBinding.selector);
        reg.intervenersOf(ghost);
        vm.prank(user);
        vm.expectRevert(ASFErrors.UnknownBinding.selector);
        reg.suspend(ghost, T.RESTRICT_FULL_STOP, bytes32(0), bytes32(0));
        assertEq(reg.rightsOf(ghost, user), 0);
    }

    function test_params_locator_update_keeps_hash() public {
        bytes32 id = adoptAs(user, input(keccak256("b")));
        vm.prank(user);
        reg.setParamsLocator(id, "ar://moved");
        T.Binding memory b = reg.bindingOf(id);
        assertEq(b.paramsLocator, "ar://moved");
        assertEq(b.paramsHash, keccak256("params"));
    }

    // ---------------------------------------------------------------------- derived bindings

    function test_derived_binding_pins_the_same_version_and_inherits_depth() public {
        T.BindingInput memory p = input(keccak256("parent"));
        p.validUntil = uint64(block.timestamp + 30 days);
        bytes32 parent = adoptAs(user, p);
        T.BindingInput memory c = input(keccak256("child"));
        c.parentBindingId = parent;
        c.validUntil = uint64(block.timestamp + 10 days);
        c.subjectKey = keccak256("sub-agent");
        bytes32 child = adoptAs(agent, c);
        T.Binding memory b = reg.bindingOf(child);
        assertEq(b.parentBindingId, parent);
        assertEq(b.depth, 1);
        (T.Verdict v,,) = reg.checkBinding(child, clause());
        assertVerdict(v, T.Verdict.Satisfied);
    }

    function test_N19_parent_must_be_active() public {
        bytes32 parent = adoptAs(user, input(keccak256("parent")));
        vm.prank(user);
        reg.suspend(parent, T.RESTRICT_FULL_STOP, bytes32(0), bytes32(0));
        T.BindingInput memory c = input(keccak256("child"));
        c.parentBindingId = parent;
        vm.prank(agent);
        vm.expectRevert(ASFErrors.ParentNotActive.selector);
        reg.adopt(c);
        c.parentBindingId = keccak256("ghost");
        vm.prank(agent);
        vm.expectRevert(ASFErrors.ParentNotActive.selector);
        reg.adopt(c);
    }

    function test_N20_parent_must_pin_the_same_specification_version() public {
        vm.prank(publisher);
        specs.publishVersion(specId, HASH2, "ipfs://spec-v2", new bytes32[](0));
        bytes32 parent = adoptAs(user, input(keccak256("parent")));
        T.BindingInput memory c = input(keccak256("child"));
        c.parentBindingId = parent;
        c.version = 2;
        c.contentHash = HASH2;
        vm.prank(agent);
        vm.expectRevert(ASFErrors.ParentMismatch.selector);
        reg.adopt(c);
    }

    function test_N21_child_window_cannot_exceed_the_parent() public {
        T.BindingInput memory p = input(keccak256("parent"));
        p.validUntil = uint64(block.timestamp + 10 days);
        bytes32 parent = adoptAs(user, p);
        T.BindingInput memory c = input(keccak256("child"));
        c.parentBindingId = parent;
        c.validUntil = 0; // open-ended child under a bounded parent
        vm.prank(agent);
        vm.expectRevert(ASFErrors.ParentWindowExceeded.selector);
        reg.adopt(c);
        c.validUntil = uint64(block.timestamp + 11 days);
        vm.prank(agent);
        vm.expectRevert(ASFErrors.ParentWindowExceeded.selector);
        reg.adopt(c);
        c.validUntil = uint64(block.timestamp + 10 days); // equal is allowed
        adoptAs(agent, c);
    }

    function test_N22_depth_is_bounded() public {
        bytes32 prev = adoptAs(user, input(keccak256("root")));
        for (uint256 d = 1; d <= T.MAX_DEPTH; d++) {
            T.BindingInput memory c = input(keccak256(abi.encode("level", d)));
            c.parentBindingId = prev;
            prev = adoptAs(user, c);
            assertEq(reg.bindingOf(prev).depth, uint8(d));
        }
        T.BindingInput memory tooDeep = input(keccak256("too deep"));
        tooDeep.parentBindingId = prev;
        vm.prank(user);
        vm.expectRevert(ASFErrors.DepthExceeded.selector);
        reg.adopt(tooDeep);
    }

    function test_supports_interface() public view {
        assertTrue(reg.supportsInterface(0x01ffc9a7));
        assertTrue(reg.supportsInterface(type(IASFBindingRegistry).interfaceId));
        assertFalse(reg.supportsInterface(0xffffffff));
    }

    function test_index_pagination() public {
        for (uint256 k = 0; k < 5; k++) adoptAs(user, input(keccak256(abi.encode("p", k))));
        assertEq(reg.countBySubject(subjectAgent, user), 5);
        assertEq(reg.bindingsBySubject(subjectAgent, user, 0, 2).length, 2);
        assertEq(reg.bindingsBySubject(subjectAgent, user, 4, 2).length, 1);
        assertEq(reg.bindingsBySubject(subjectAgent, user, 5, 2).length, 0);
        assertEq(reg.bindingsBySubject(subjectAgent, user, 0, 0).length, 5, "limit 0 = all");
        assertEq(reg.bindingsByScope(scopeWallet, user, 1, 10).length, 4);
    }

    function test_N59_an_interveners_suspension_is_a_standing_stop_that_outlives_the_record() public {
        // guardian may suspend and resume; the adopter's own suspensions record no stop
        bytes32 id = adoptAs(user, withGuardian(input(keccak256("b")), T.RIGHT_SUSPEND | T.RIGHT_RESUME));
        vm.prank(user);
        reg.suspend(id, T.RESTRICT_NO_NEW_RISK, bytes32(0), keccak256("self"));
        assertEq(reg.stopOf(user, subjectAgent, address(specs), specId, user).bindingId, bytes32(0));
        vm.prank(user);
        reg.resume(id, bytes32(0));

        // the guardian's suspension records a stop against the adopter for the subject and the specification
        vm.prank(guardian);
        vm.expectEmit(true, true, true, true);
        emit IASFBindingRegistry.StopRecorded(
            user, subjectAgent, address(specs), specId, guardian, id, T.RESTRICT_NO_NEW_RISK | T.RESTRICT_DERISK_ONLY, keccak256("resp")
        );
        reg.suspend(id, T.RESTRICT_NO_NEW_RISK | T.RESTRICT_DERISK_ONLY, keccak256("resp"), keccak256("alert"));
        T.Stop memory stop = reg.stopOf(user, subjectAgent, address(specs), specId, guardian);
        assertEq(stop.bindingId, id);
        assertEq(stop.restrictions, T.RESTRICT_NO_NEW_RISK | T.RESTRICT_DERISK_ONLY);
        assertEq(stop.responseRef, keccak256("resp"));
        assertEq(stop.since, uint64(START));
        // keyed by the intervener, the subject and the specification: other keys carry nothing
        assertEq(reg.stopOf(user, subjectAgent, address(specs), specId, rando).bindingId, bytes32(0));
        assertEq(reg.stopOf(user, keccak256("other subject"), address(specs), specId, guardian).bindingId, bytes32(0));
        assertEq(reg.stopOf(rando, subjectAgent, address(specs), specId, guardian).bindingId, bytes32(0));

        // termination by the adopter keeps the suspension fields on the record and leaves the stop standing
        vm.prank(user);
        reg.terminate(id, keccak256("replaced"));
        T.Binding memory b = reg.bindingOf(id);
        assertEq(uint8(b.state), uint8(T.BindingState.Terminated));
        assertEq(b.suspendedBy, guardian);
        assertEq(b.restrictions, T.RESTRICT_NO_NEW_RISK | T.RESTRICT_DERISK_ONLY);
        assertEq(b.responseRef, keccak256("resp"));
        assertEq(reg.stopOf(user, subjectAgent, address(specs), specId, guardian).bindingId, id);

        // Terminated is terminal: nobody resumes the record, not even the guardian
        vm.prank(guardian);
        vm.expectRevert(ASFErrors.InvalidState.selector);
        reg.resume(id, bytes32(0));
        // the stop is the guardian's: the adopter cannot lift it, nor a stranger
        vm.prank(user);
        vm.expectRevert(ASFErrors.NotAuthorized.selector);
        reg.liftStop(user, subjectAgent, address(specs), specId, guardian, bytes32(0));
        vm.prank(rando);
        vm.expectRevert(ASFErrors.NotAuthorized.selector);
        reg.liftStop(user, subjectAgent, address(specs), specId, guardian, bytes32(0));
        // the guardian lifts it; the record stays Terminated
        vm.prank(guardian);
        vm.expectEmit(true, true, true, true);
        emit IASFBindingRegistry.StopLifted(user, subjectAgent, address(specs), specId, guardian, guardian, keccak256("alert over"));
        reg.liftStop(user, subjectAgent, address(specs), specId, guardian, keccak256("alert over"));
        assertEq(reg.stopOf(user, subjectAgent, address(specs), specId, guardian).bindingId, bytes32(0));
        assertEq(uint8(reg.bindingOf(id).state), uint8(T.BindingState.Terminated), "the record stays Terminated");
        // nothing left to lift
        vm.prank(guardian);
        vm.expectRevert(ASFErrors.InvalidState.selector);
        reg.liftStop(user, subjectAgent, address(specs), specId, guardian, bytes32(0));

        // a resumption by the guardian itself lifts its stop together with the record's suspension
        bytes32 id2 = adoptAs(user, withGuardian(input(keccak256("b2")), T.RIGHT_SUSPEND | T.RIGHT_RESUME));
        vm.prank(guardian);
        reg.suspend(id2, T.RESTRICT_FULL_STOP, bytes32(0), keccak256("alert"));
        assertEq(reg.stopOf(user, subjectAgent, address(specs), specId, guardian).bindingId, id2);
        vm.prank(guardian);
        vm.expectEmit(true, true, true, true);
        emit IASFBindingRegistry.StopLifted(user, subjectAgent, address(specs), specId, guardian, guardian, keccak256("over"));
        reg.resume(id2, keccak256("over"));
        assertEq(reg.stopOf(user, subjectAgent, address(specs), specId, guardian).bindingId, bytes32(0));
        assertEq(reg.bindingOf(id2).suspendedBy, address(0), "resume clears the suspension fields");

        // a resumption by another holder of the resume right reopens the record and leaves the stop standing
        T.BindingInput memory i3 = input(keccak256("b3"));
        T.Intervener[] memory iv = new T.Intervener[](2);
        iv[0] = T.Intervener({account: guardian, rights: T.RIGHT_SUSPEND});
        iv[1] = T.Intervener({account: rando, rights: T.RIGHT_RESUME});
        i3.interveners = iv;
        bytes32 id3 = adoptAs(user, i3);
        vm.prank(guardian);
        reg.suspend(id3, T.RESTRICT_FULL_STOP, bytes32(0), keccak256("alert"));
        vm.prank(rando);
        reg.resume(id3, keccak256("decision"));
        assertEq(uint8(reg.bindingOf(id3).state), uint8(T.BindingState.Active));
        assertEq(reg.stopOf(user, subjectAgent, address(specs), specId, guardian).bindingId, id3, "the executor's resumption does not lift the guardian's stop");
        vm.prank(rando);
        vm.expectRevert(ASFErrors.NotAuthorized.selector);
        reg.liftStop(user, subjectAgent, address(specs), specId, guardian, bytes32(0));

        // the guardian names the executor as its lifter: the executor lifts, by liftStop or by resuming
        vm.prank(guardian);
        vm.expectEmit(true, false, false, true);
        emit IASFBindingRegistry.StopLifterSet(guardian, rando);
        reg.setStopLifter(rando);
        assertEq(reg.stopLifterOf(guardian), rando);
        vm.prank(rando);
        reg.liftStop(user, subjectAgent, address(specs), specId, guardian, keccak256("reviewed"));
        assertEq(reg.stopOf(user, subjectAgent, address(specs), specId, guardian).bindingId, bytes32(0));
        vm.prank(guardian);
        reg.suspend(id3, T.RESTRICT_FULL_STOP, bytes32(0), keccak256("alert"));
        vm.prank(rando);
        reg.resume(id3, keccak256("reviewed"));
        assertEq(reg.stopOf(user, subjectAgent, address(specs), specId, guardian).bindingId, bytes32(0), "the named lifter's resumption lifts the stop");
        // the naming is revoked with a zero account
        vm.prank(guardian);
        reg.setStopLifter(address(0));
        assertEq(reg.stopLifterOf(guardian), address(0));
        vm.prank(guardian);
        reg.suspend(id3, T.RESTRICT_FULL_STOP, bytes32(0), keccak256("alert"));
        vm.prank(rando);
        reg.resume(id3, keccak256("decision"));
        assertEq(reg.stopOf(user, subjectAgent, address(specs), specId, guardian).bindingId, id3);
    }

    function test_N65_a_later_suspension_widens_a_standing_stop_and_never_replaces_it() public {
        bytes32 b1 = adoptAs(user, withGuardian(input(keccak256("b1")), T.RIGHT_SUSPEND | T.RIGHT_RESUME));
        bytes32 b2 = adoptAs(user, withGuardian(input(keccak256("b2")), T.RIGHT_SUSPEND | T.RIGHT_RESUME));
        vm.prank(guardian);
        reg.suspend(b1, T.RESTRICT_FULL_STOP, keccak256("resp-1"), keccak256("alert"));
        vm.warp(START + 100);
        // a second, milder suspension through another binding widens the stop's set (union) and does not replace
        // the stricter one; the stop keeps its first recording time, moves to the latest binding and keeps the
        // response document when the later suspension supplies none
        vm.prank(guardian);
        vm.expectEmit(true, true, true, true);
        emit IASFBindingRegistry.StopRecorded(
            user, subjectAgent, address(specs), specId, guardian, b2, T.RESTRICT_FULL_STOP | T.RESTRICT_NO_NEW_RISK, keccak256("resp-1")
        );
        reg.suspend(b2, T.RESTRICT_NO_NEW_RISK, bytes32(0), keccak256("alert 2"));
        T.Stop memory stop = reg.stopOf(user, subjectAgent, address(specs), specId, guardian);
        assertEq(stop.restrictions, T.RESTRICT_FULL_STOP | T.RESTRICT_NO_NEW_RISK);
        assertEq(stop.responseRef, keccak256("resp-1"));
        assertEq(stop.bindingId, b2);
        assertEq(stop.since, uint64(START));
        // the records keep their own sets and their own response documents: the stop's document is the latest
        // supplied, the earlier one stays on the record it was supplied with (and in the StopRecorded event)
        assertEq(reg.bindingOf(b1).restrictions, T.RESTRICT_FULL_STOP);
        assertEq(reg.bindingOf(b2).restrictions, T.RESTRICT_NO_NEW_RISK);
        assertEq(reg.bindingOf(b1).responseRef, keccak256("resp-1"));
        assertEq(reg.bindingOf(b2).responseRef, bytes32(0));
        // the guardian resuming one of its suspensions lifts its stop (the stop is one object, the guardian's);
        // the other record stays Suspended on its own account
        vm.prank(guardian);
        reg.resume(b1, keccak256("over"));
        assertEq(reg.stopOf(user, subjectAgent, address(specs), specId, guardian).bindingId, bytes32(0));
        assertEq(uint8(reg.bindingOf(b2).state), uint8(T.BindingState.Suspended));
        // a new suspension after the lift starts a new stop, with a new time and the new response document
        vm.warp(START + 200);
        vm.prank(guardian);
        reg.suspend(b1, T.RESTRICT_DERISK_ONLY, keccak256("resp-3"), keccak256("alert 3"));
        stop = reg.stopOf(user, subjectAgent, address(specs), specId, guardian);
        assertEq(stop.restrictions, T.RESTRICT_DERISK_ONLY);
        assertEq(stop.responseRef, keccak256("resp-3"));
        assertEq(stop.since, uint64(START + 200));
        // a later suspension that supplies a response document replaces the stop's document
        bytes32 b3 = adoptAs(user, withGuardian(input(keccak256("b3")), T.RIGHT_SUSPEND | T.RIGHT_RESUME));
        vm.prank(guardian);
        reg.suspend(b3, T.RESTRICT_SHRINK, keccak256("resp-4"), keccak256("alert 4"));
        stop = reg.stopOf(user, subjectAgent, address(specs), specId, guardian);
        assertEq(stop.restrictions, T.RESTRICT_DERISK_ONLY | T.RESTRICT_SHRINK);
        assertEq(stop.responseRef, keccak256("resp-4"));
        assertEq(stop.bindingId, b3);
        assertEq(reg.bindingOf(b1).responseRef, keccak256("resp-3"), "the earlier document stays on its record");
        assertEq(reg.bindingOf(b3).responseRef, keccak256("resp-4"));
    }

    function test_N70_an_interveners_suspension_is_never_blocked_by_an_existing_one() public {
        // a suspend-only guardian: before revision 9 the adopter could lock it out of its escalation path by
        // suspending its own binding first with a milder set (suspend reverted with InvalidState, resume with
        // NotAuthorized, and the record stayed at the adopter's set until the adopter chose to resume)
        bytes32 id = adoptAs(user, withGuardian(input(keccak256("b")), T.RIGHT_SUSPEND));
        vm.prank(user);
        reg.suspend(id, T.RESTRICT_DERISK_ONLY, keccak256("own"), keccak256("maintenance"));
        assertEq(reg.bindingOf(id).suspendedBy, user);
        // the guardian escalates in one call: its suspension starts the record afresh, the record becomes the
        // guardian's with the adopter's set kept as the adopter's share, and the stop is recorded
        vm.prank(guardian);
        vm.expectEmit(true, true, true, true);
        emit IASFBindingRegistry.StopRecorded(
            user, subjectAgent, address(specs), specId, guardian, id, T.RESTRICT_FULL_STOP, keccak256("stop")
        );
        vm.expectEmit(true, true, true, true);
        emit IASFBindingRegistry.BindingStateChanged(
            id,
            T.BindingState.Suspended,
            T.BindingState.Suspended,
            T.RESTRICT_DERISK_ONLY | T.RESTRICT_FULL_STOP,
            keccak256("stop"),
            guardian,
            keccak256("alert")
        );
        reg.suspend(id, T.RESTRICT_FULL_STOP, keccak256("stop"), keccak256("alert"));
        T.Binding memory b = reg.bindingOf(id);
        assertEq(uint8(b.state), uint8(T.BindingState.Suspended));
        assertEq(b.restrictions, T.RESTRICT_DERISK_ONLY | T.RESTRICT_FULL_STOP, "the guardian's set joins the adopter's share");
        assertEq(b.responseRef, keccak256("stop"), "the guardian's document replaces the adopter's");
        assertEq(b.suspendedBy, guardian, "the record is now the guardian's");
        T.Stop memory stop = reg.stopOf(user, subjectAgent, address(specs), specId, guardian);
        assertEq(stop.restrictions, T.RESTRICT_FULL_STOP);
        assertEq(stop.bindingId, id);
        // the adopter cannot lift the guardian's suspension: its resumption withdraws its own share, the record stays
        // at the guardian's set, and with nothing left to withdraw it reverts; the suspend-only guardian cannot resume
        // either, as before, and the adopter keeps the right to terminate
        vm.prank(user);
        vm.expectEmit(true, true, true, true);
        emit IASFBindingRegistry.BindingStateChanged(
            id, T.BindingState.Suspended, T.BindingState.Suspended, T.RESTRICT_FULL_STOP, keccak256("stop"), user, keccak256("own over")
        );
        reg.resume(id, keccak256("own over"));
        assertEq(uint8(reg.bindingOf(id).state), uint8(T.BindingState.Suspended));
        vm.prank(user);
        vm.expectRevert(ASFErrors.NotAuthorized.selector);
        reg.resume(id, bytes32(0));
        vm.prank(guardian);
        vm.expectRevert(ASFErrors.NotAuthorized.selector);
        reg.resume(id, bytes32(0));
        // the guardian may widen further; a document is kept when none is supplied
        vm.prank(guardian);
        reg.suspend(id, T.RESTRICT_NO_NEW_RISK, bytes32(0), keccak256("more"));
        b = reg.bindingOf(id);
        assertEq(b.restrictions, T.RESTRICT_FULL_STOP | T.RESTRICT_NO_NEW_RISK);
        assertEq(b.responseRef, keccak256("stop"));
        assertEq(reg.stopOf(user, subjectAgent, address(specs), specId, guardian).restrictions, T.RESTRICT_FULL_STOP | T.RESTRICT_NO_NEW_RISK);
        // a stranger still cannot suspend; after termination the record never changes again (a later suspension by
        // the guardian records into its stop only, N74)
        vm.prank(rando);
        vm.expectRevert(ASFErrors.NotAuthorized.selector);
        reg.suspend(id, T.RESTRICT_SHRINK, bytes32(0), bytes32(0));
        vm.prank(user);
        reg.terminate(id, keccak256("replaced"));
        vm.prank(guardian);
        reg.suspend(id, T.RESTRICT_SHRINK, bytes32(0), bytes32(0));
        b = reg.bindingOf(id);
        assertEq(uint8(b.state), uint8(T.BindingState.Terminated));
        assertEq(b.restrictions, T.RESTRICT_FULL_STOP | T.RESTRICT_NO_NEW_RISK, "the terminated record is unchanged");
        assertEq(b.suspendedBy, guardian, "the terminated record shows who stopped it");
        assertEq(
            reg.stopOf(user, subjectAgent, address(specs), specId, guardian).restrictions,
            T.RESTRICT_FULL_STOP | T.RESTRICT_NO_NEW_RISK | T.RESTRICT_SHRINK,
            "the guardian's stop widened through the terminated record"
        );

        // with the resume right, the guardian recovers in one call too and its own resumption lifts its stop
        bytes32 id2 = adoptAs(user, withGuardian(input(keccak256("b2")), T.RIGHT_SUSPEND | T.RIGHT_RESUME));
        vm.prank(user);
        reg.suspend(id2, T.RESTRICT_DERISK_ONLY, bytes32(0), keccak256("maintenance"));
        vm.prank(guardian);
        reg.suspend(id2, T.RESTRICT_FULL_STOP, keccak256("stop-2"), keccak256("alert"));
        assertEq(reg.bindingOf(id2).suspendedBy, guardian);
        vm.prank(guardian);
        reg.resume(id2, keccak256("over"));
        assertEq(uint8(reg.bindingOf(id2).state), uint8(T.BindingState.Active));
        assertEq(reg.stopOf(user, subjectAgent, address(specs), specId, guardian).bindingId, bytes32(0), "the guardian's resumption lifted its stop");
    }

    function test_N71_a_second_interveners_widening_keeps_the_record_with_the_first_and_its_stop_its_own() public {
        // the adopter added a suspend-only intervener of its own (allowed next to the required one) and the
        // required intervener holds the suspend and the resume right
        T.Intervener[] memory two = new T.Intervener[](2);
        two[0] = T.Intervener({account: rando, rights: T.RIGHT_SUSPEND});
        two[1] = T.Intervener({account: guardian, rights: T.RIGHT_SUSPEND | T.RIGHT_RESUME});
        T.BindingInput memory i = input(keccak256("b"));
        i.interveners = two;
        bytes32 id = adoptAs(user, i);
        // the extra intervener suspends first with a mild set: the record is its, with its stop recorded
        vm.prank(rando);
        reg.suspend(id, T.RESTRICT_NO_NEW_RISK, keccak256("mild"), keccak256("first"));
        assertEq(reg.bindingOf(id).suspendedBy, rando);
        // the guardian widens: the record keeps the first intervener and that intervener's document (a record's
        // document is always its owner's), the set is the union, and the guardian's stop is recorded separately from
        // the first intervener's, with the guardian's document
        vm.prank(guardian);
        reg.suspend(id, T.RESTRICT_FULL_STOP, keccak256("stop"), keccak256("escalation"));
        T.Binding memory b = reg.bindingOf(id);
        assertEq(b.suspendedBy, rando, "the record stays with the intervener that suspended it");
        assertEq(b.restrictions, T.RESTRICT_NO_NEW_RISK | T.RESTRICT_FULL_STOP);
        assertEq(b.responseRef, keccak256("mild"), "the record keeps its owner's document");
        assertEq(reg.stopOf(user, subjectAgent, address(specs), specId, guardian).responseRef, keccak256("stop"));
        assertEq(reg.stopOf(user, subjectAgent, address(specs), specId, rando).responseRef, keccak256("mild"));
        assertEq(reg.stopOf(user, subjectAgent, address(specs), specId, rando).restrictions, T.RESTRICT_NO_NEW_RISK);
        assertEq(reg.stopOf(user, subjectAgent, address(specs), specId, guardian).restrictions, T.RESTRICT_FULL_STOP);
        // the adopter cannot resume (the record is an intervener's); the guardian, holding the resume right, reopens
        // it, which lifts no stop of its own since the record carries the first intervener's suspension
        vm.prank(user);
        vm.expectRevert(ASFErrors.NotAuthorized.selector);
        reg.resume(id, bytes32(0));
        vm.prank(guardian);
        reg.resume(id, keccak256("reopened"));
        assertEq(uint8(reg.bindingOf(id).state), uint8(T.BindingState.Active));
        assertEq(reg.stopOf(user, subjectAgent, address(specs), specId, guardian).restrictions, T.RESTRICT_FULL_STOP, "the guardian's stop stands");
        assertEq(reg.stopOf(user, subjectAgent, address(specs), specId, rando).restrictions, T.RESTRICT_NO_NEW_RISK, "so does the first intervener's");
        // each intervener lifts its own stop through liftStop
        vm.prank(guardian);
        reg.liftStop(user, subjectAgent, address(specs), specId, guardian, keccak256("closed"));
        vm.prank(rando);
        reg.liftStop(user, subjectAgent, address(specs), specId, rando, keccak256("closed"));
        assertEq(reg.stopOf(user, subjectAgent, address(specs), specId, guardian).bindingId, bytes32(0));
        assertEq(reg.stopOf(user, subjectAgent, address(specs), specId, rando).bindingId, bytes32(0));
    }

    function test_N73_a_records_document_is_always_its_owners() public {
        // the guardian (required) and an additional suspend-only intervener chosen by the adopter
        T.Intervener[] memory two = new T.Intervener[](2);
        two[0] = T.Intervener({account: guardian, rights: T.RIGHT_SUSPEND});
        two[1] = T.Intervener({account: rando, rights: T.RIGHT_SUSPEND});
        T.BindingInput memory i = input(keccak256("b"));
        i.interveners = two;
        bytes32 id = adoptAs(user, i);
        // the adopter suspends itself with de-risk only and its own document
        vm.prank(user);
        reg.suspend(id, T.RESTRICT_DERISK_ONLY, keccak256("own: unwinding allowed"), keccak256("maintenance"));
        // the guardian's urgent full stop supplies no document yet: the record starts afresh as the guardian's and
        // carries no document; the adopter's set stays as its share, but the adopter's document, which allowed
        // unwinding, no longer describes the record
        uint8 urgent = T.RESTRICT_DERISK_ONLY | T.RESTRICT_FULL_STOP;
        vm.prank(guardian);
        vm.expectEmit(true, true, true, true);
        emit IASFBindingRegistry.BindingStateChanged(
            id, T.BindingState.Suspended, T.BindingState.Suspended, urgent, bytes32(0), guardian, keccak256("urgent")
        );
        reg.suspend(id, T.RESTRICT_FULL_STOP, bytes32(0), keccak256("urgent"));
        T.Binding memory b = reg.bindingOf(id);
        assertEq(b.suspendedBy, guardian);
        assertEq(b.responseRef, bytes32(0), "the guardian has published no document yet");
        // the guardian publishes its document with a further widening of its own record: the record takes it
        vm.prank(guardian);
        reg.suspend(id, T.RESTRICT_NO_NEW_RISK, keccak256("guardian: everything stops"), keccak256("document"));
        assertEq(reg.bindingOf(id).responseRef, keccak256("guardian: everything stops"));
        // the adopter's extra intervener widens with a milder document: the set widens, the record keeps the
        // guardian's document, and the extra intervener's document is the document of its own stop
        vm.prank(rando);
        vm.expectEmit(true, true, true, true);
        emit IASFBindingRegistry.BindingStateChanged(
            id,
            T.BindingState.Suspended,
            T.BindingState.Suspended,
            urgent | T.RESTRICT_NO_NEW_RISK | T.RESTRICT_ESSENTIAL_ONLY,
            keccak256("guardian: everything stops"),
            rando,
            keccak256("extra")
        );
        reg.suspend(id, T.RESTRICT_ESSENTIAL_ONLY, keccak256("extra: repayments may continue"), keccak256("extra"));
        b = reg.bindingOf(id);
        assertEq(b.suspendedBy, guardian, "the record stays the guardian's");
        assertEq(b.responseRef, keccak256("guardian: everything stops"), "and keeps the guardian's document");
        assertEq(b.restrictions, urgent | T.RESTRICT_NO_NEW_RISK | T.RESTRICT_ESSENTIAL_ONLY);
        assertEq(reg.stopOf(user, subjectAgent, address(specs), specId, guardian).responseRef, keccak256("guardian: everything stops"));
        assertEq(reg.stopOf(user, subjectAgent, address(specs), specId, rando).responseRef, keccak256("extra: repayments may continue"));
        // the extra intervener can churn its own stop's document, never the record's
        vm.prank(rando);
        reg.suspend(id, T.RESTRICT_ESSENTIAL_ONLY, keccak256("extra: again"), keccak256("extra 2"));
        assertEq(reg.bindingOf(id).responseRef, keccak256("guardian: everything stops"));
        assertEq(reg.stopOf(user, subjectAgent, address(specs), specId, rando).responseRef, keccak256("extra: again"));
        // nor can the adopter: its suspension of the guardian's record adds to its share and leaves the document
        vm.prank(user);
        reg.suspend(id, T.RESTRICT_SHRINK, keccak256("own: shrink as well"), keccak256("own more"));
        b = reg.bindingOf(id);
        assertEq(b.responseRef, keccak256("guardian: everything stops"));
        assertEq(b.restrictions, urgent | T.RESTRICT_NO_NEW_RISK | T.RESTRICT_ESSENTIAL_ONLY | T.RESTRICT_SHRINK);
    }

    function test_N74_termination_does_not_block_an_interveners_stop() public {
        // the adopter terminates its binding before the suspend-only guardian's suspension lands
        bytes32 id = adoptAs(user, withGuardian(input(keccak256("b")), T.RIGHT_SUSPEND));
        vm.prank(user);
        reg.terminate(id, keccak256("ended"));
        T.Binding memory before = reg.bindingOf(id);
        vm.warp(START + 50);
        // the guardian's suspension records its stop through the terminated record, which does not change
        vm.prank(guardian);
        vm.expectEmit(true, true, true, true);
        emit IASFBindingRegistry.StopRecorded(user, subjectAgent, address(specs), specId, guardian, id, T.RESTRICT_FULL_STOP, keccak256("stop"));
        vm.expectEmit(true, true, true, true);
        emit IASFBindingRegistry.BindingStateChanged(
            id, T.BindingState.Terminated, T.BindingState.Terminated, 0, bytes32(0), guardian, keccak256("report")
        );
        reg.suspend(id, T.RESTRICT_FULL_STOP, keccak256("stop"), keccak256("report"));
        T.Binding memory afterB = reg.bindingOf(id);
        assertEq(uint8(afterB.state), uint8(T.BindingState.Terminated));
        assertEq(afterB.restrictions, before.restrictions);
        assertEq(afterB.responseRef, before.responseRef);
        assertEq(afterB.suspendedBy, before.suspendedBy);
        assertEq(afterB.stateChangedAt, before.stateChangedAt, "the terminated record never changes");
        T.Stop memory stop = reg.stopOf(user, subjectAgent, address(specs), specId, guardian);
        assertEq(stop.bindingId, id);
        assertEq(stop.restrictions, T.RESTRICT_FULL_STOP);
        assertEq(stop.since, uint64(START + 50));
        // a fresh binding of the adopter fails every clause naming the guardian
        bytes32 fresh = adoptAs(user, withGuardian(input(keccak256("fresh")), T.RIGHT_SUSPEND));
        T.Clause memory c = clause();
        c.interveners = new T.Intervener[](1);
        c.interveners[0] = T.Intervener({account: guardian, rights: T.RIGHT_SUSPEND});
        (T.Verdict v, T.Reason r, uint8 set) = reg.checkBinding(fresh, c);
        assertEq(uint8(v), uint8(T.Verdict.NotSatisfied));
        assertEq(uint8(r), uint8(T.Reason.StoppedByIntervener));
        assertEq(set, T.RESTRICT_FULL_STOP);
        // the adopter cannot suspend its terminated record, a stranger cannot, nor an intervener without the
        // suspend right; nobody resumes a terminated record
        vm.prank(user);
        vm.expectRevert(ASFErrors.InvalidState.selector);
        reg.suspend(id, T.RESTRICT_NO_NEW_RISK, bytes32(0), bytes32(0));
        vm.prank(rando);
        vm.expectRevert(ASFErrors.NotAuthorized.selector);
        reg.suspend(id, T.RESTRICT_NO_NEW_RISK, bytes32(0), bytes32(0));
        vm.prank(guardian);
        vm.expectRevert(ASFErrors.InvalidState.selector);
        reg.resume(id, bytes32(0));
        // a second suspension through the terminated record widens the stop; the guardian lifts it with liftStop
        vm.prank(guardian);
        reg.suspend(id, T.RESTRICT_NO_NEW_RISK, bytes32(0), keccak256("more"));
        stop = reg.stopOf(user, subjectAgent, address(specs), specId, guardian);
        assertEq(stop.restrictions, T.RESTRICT_FULL_STOP | T.RESTRICT_NO_NEW_RISK);
        assertEq(stop.responseRef, keccak256("stop"), "a zero document keeps the stop's document");
        assertEq(stop.since, uint64(START + 50));
        vm.prank(guardian);
        reg.liftStop(user, subjectAgent, address(specs), specId, guardian, keccak256("closed"));
        (T.Verdict v2,,) = reg.checkBinding(fresh, c);
        assertEq(uint8(v2), uint8(T.Verdict.Satisfied));
        // an intervener holding only the terminate right cannot record a stop through it
        T.BindingInput memory t = input(keccak256("t"));
        t.interveners = new T.Intervener[](1);
        t.interveners[0] = T.Intervener({account: rando, rights: T.RIGHT_TERMINATE});
        bytes32 tid = adoptAs(user, t);
        vm.prank(user);
        reg.terminate(tid, bytes32(0));
        vm.prank(rando);
        vm.expectRevert(ASFErrors.NotAuthorized.selector);
        reg.suspend(tid, T.RESTRICT_FULL_STOP, bytes32(0), bytes32(0));
    }

    function test_N76_a_withdrawn_suspension_returns_the_record_to_its_adopter() public {
        // a suspend-only guardian: before revision 11, once it lifted its stop the record stayed Suspended under an
        // account that was never granted the resume right, and termination was the only way out
        bytes32 id = adoptAs(user, withGuardian(input(keccak256("b")), T.RIGHT_SUSPEND));
        vm.prank(guardian);
        reg.suspend(id, T.RESTRICT_FULL_STOP, keccak256("stop"), keccak256("alert"));
        // while the guardian's stop stands, neither the adopter nor the suspend-only guardian can resume
        vm.prank(user);
        vm.expectRevert(ASFErrors.NotAuthorized.selector);
        reg.resume(id, bytes32(0));
        vm.prank(guardian);
        vm.expectRevert(ASFErrors.NotAuthorized.selector);
        reg.resume(id, bytes32(0));
        // the guardian lifts its stop; lifting does not reopen the record
        vm.prank(guardian);
        reg.liftStop(user, subjectAgent, address(specs), specId, guardian, keccak256("closed"));
        T.Binding memory b = reg.bindingOf(id);
        assertEq(uint8(b.state), uint8(T.BindingState.Suspended), "lifting the stop does not reopen the record");
        assertEq(b.suspendedBy, guardian);
        assertEq(b.restrictions, T.RESTRICT_FULL_STOP);
        assertEq(b.responseRef, keccak256("stop"));
        (T.Verdict v, T.Reason r, uint8 set) = reg.checkBinding(id, clause());
        assertVerdict(v, T.Verdict.NotSatisfied);
        assertReason(r, T.Reason.Suspended);
        assertEq(set, T.RESTRICT_FULL_STOP);
        // the record is the adopter's again: the adopter resumes it, and the resumption lifts no stop
        vm.recordLogs();
        vm.prank(user);
        reg.resume(id, keccak256("over"));
        Vm.Log[] memory logs = vm.getRecordedLogs();
        assertEq(logs.length, 1, "BindingStateChanged only");
        assertEq(logs[0].topics[0], IASFBindingRegistry.BindingStateChanged.selector);
        b = reg.bindingOf(id);
        assertEq(uint8(b.state), uint8(T.BindingState.Active));
        assertEq(b.suspendedBy, address(0));
        (v,,) = reg.checkBinding(id, clause());
        assertVerdict(v, T.Verdict.Satisfied);

        // one lift releases every record the stop was recorded through, for good
        bytes32 b1 = adoptAs(user, withGuardian(input(keccak256("b1")), T.RIGHT_SUSPEND));
        bytes32 b2 = adoptAs(user, withGuardian(input(keccak256("b2")), T.RIGHT_SUSPEND));
        vm.startPrank(guardian);
        reg.suspend(b1, T.RESTRICT_NO_NEW_RISK, bytes32(0), keccak256("1"));
        reg.suspend(b2, T.RESTRICT_NO_NEW_RISK, bytes32(0), keccak256("2"));
        reg.liftStop(user, subjectAgent, address(specs), specId, guardian, keccak256("closed"));
        vm.stopPrank();
        vm.prank(user);
        reg.resume(b1, bytes32(0));
        // a stop the guardian records later, through another binding, holds that binding and not the released one
        bytes32 b3 = adoptAs(user, withGuardian(input(keccak256("b3")), T.RIGHT_SUSPEND));
        vm.prank(guardian);
        reg.suspend(b3, T.RESTRICT_FULL_STOP, bytes32(0), keccak256("3"));
        vm.prank(user);
        vm.expectRevert(ASFErrors.NotAuthorized.selector);
        reg.resume(b3, bytes32(0));
        vm.prank(user);
        reg.resume(b2, bytes32(0));
        assertEq(uint8(reg.bindingOf(b2).state), uint8(T.BindingState.Active), "the released record stays the adopter's");
        // the lifter the guardian names withdraws the new stop as well, which releases the record held by it
        address lifter = address(0x11F7);
        vm.prank(guardian);
        reg.setStopLifter(lifter);
        vm.prank(lifter);
        reg.liftStop(user, subjectAgent, address(specs), specId, guardian, keccak256("reviewed"));
        vm.prank(user);
        reg.resume(b3, bytes32(0));
        assertEq(uint8(reg.bindingOf(b3).state), uint8(T.BindingState.Active));
        // a terminated record is still never resumed
        vm.prank(guardian);
        reg.suspend(b1, T.RESTRICT_FULL_STOP, bytes32(0), keccak256("4"));
        vm.prank(user);
        reg.terminate(b1, bytes32(0));
        vm.prank(guardian);
        reg.liftStop(user, subjectAgent, address(specs), specId, guardian, keccak256("closed"));
        vm.prank(user);
        vm.expectRevert(ASFErrors.InvalidState.selector);
        reg.resume(b1, bytes32(0));
    }

    function test_N77_the_adopters_own_suspension_taken_over_by_an_intervener_returns_when_its_stop_is_lifted() public {
        // the N70 sequence: the adopter suspends itself, the suspend-only guardian widens and the record is the
        // guardian's, with the adopter's set kept as its share
        bytes32 id = adoptAs(user, withGuardian(input(keccak256("b")), T.RIGHT_SUSPEND));
        vm.prank(user);
        reg.suspend(id, T.RESTRICT_DERISK_ONLY, keccak256("own"), keccak256("maintenance"));
        vm.prank(guardian);
        reg.suspend(id, T.RESTRICT_FULL_STOP, keccak256("stop"), keccak256("alert"));
        assertEq(reg.bindingOf(id).suspendedBy, guardian);
        // once the guardian lifts its stop the record is released, still suspended at the adopter's share and the set
        // the guardian left; the adopter may add to its share, and it resumes the record
        vm.prank(guardian);
        reg.liftStop(user, subjectAgent, address(specs), specId, guardian, keccak256("closed"));
        (,, uint8 set) = reg.checkBinding(id, clause());
        assertEq(set, T.RESTRICT_DERISK_ONLY | T.RESTRICT_FULL_STOP);
        vm.prank(user);
        reg.suspend(id, T.RESTRICT_NO_NEW_RISK, bytes32(0), keccak256("own more"));
        (,, set) = reg.checkBinding(id, clause());
        assertEq(set, T.RESTRICT_DERISK_ONLY | T.RESTRICT_FULL_STOP | T.RESTRICT_NO_NEW_RISK);
        vm.prank(user);
        reg.resume(id, keccak256("over"));
        assertEq(uint8(reg.bindingOf(id).state), uint8(T.BindingState.Active));
    }

    function test_N78_a_record_is_released_only_when_every_intervener_holding_it_has_withdrawn() public {
        // an additional suspend-only intervener chosen by the adopter, and the required guardian, also suspend-only
        T.Intervener[] memory two = new T.Intervener[](2);
        two[0] = T.Intervener({account: rando, rights: T.RIGHT_SUSPEND});
        two[1] = T.Intervener({account: guardian, rights: T.RIGHT_SUSPEND});
        T.BindingInput memory i = input(keccak256("b"));
        i.interveners = two;
        bytes32 id = adoptAs(user, i);
        vm.prank(rando);
        reg.suspend(id, T.RESTRICT_NO_NEW_RISK, keccak256("mild"), keccak256("first"));
        vm.prank(guardian);
        reg.suspend(id, T.RESTRICT_FULL_STOP, keccak256("stop"), keccak256("escalation"));
        T.Binding memory b = reg.bindingOf(id);
        assertEq(b.suspendedBy, rando, "the record keeps the account whose suspension started it");
        assertEq(b.responseRef, keccak256("mild"), "and its document");
        assertEq(b.restrictions, T.RESTRICT_NO_NEW_RISK | T.RESTRICT_FULL_STOP, "both interveners hold it");
        // the guardian withdraws: the first intervener still holds the record, whose set is now that intervener's
        vm.prank(guardian);
        reg.liftStop(user, subjectAgent, address(specs), specId, guardian, keccak256("closed"));
        vm.prank(user);
        vm.expectRevert(ASFErrors.NotAuthorized.selector);
        reg.resume(id, bytes32(0));
        (T.Verdict v, T.Reason r, uint8 set) = reg.checkBinding(id, clause());
        assertVerdict(v, T.Verdict.NotSatisfied);
        assertReason(r, T.Reason.Suspended);
        assertEq(set, T.RESTRICT_NO_NEW_RISK, "a withdrawn widening leaves the record's set");
        // the guardian stops again and holds the record again; the record keeps its document
        vm.prank(guardian);
        reg.suspend(id, T.RESTRICT_FULL_STOP, keccak256("stop-2"), keccak256("again"));
        assertEq(reg.bindingOf(id).suspendedBy, rando);
        assertEq(reg.bindingOf(id).responseRef, keccak256("mild"));
        // the first intervener withdraws: the guardian holds the record on its own, and the adopter still cannot
        // resume it, although the guardian's suspension did not start it
        vm.prank(rando);
        reg.liftStop(user, subjectAgent, address(specs), specId, rando, keccak256("withdrawn"));
        vm.prank(user);
        vm.expectRevert(ASFErrors.NotAuthorized.selector);
        reg.resume(id, bytes32(0));
        (v, r, set) = reg.checkBinding(id, clause());
        assertReason(r, T.Reason.Suspended);
        assertEq(set, T.RESTRICT_FULL_STOP, "the record's set is the guardian's");
        T.Clause memory named = clause();
        named.interveners = new T.Intervener[](1);
        named.interveners[0] = T.Intervener({account: guardian, rights: T.RIGHT_SUSPEND});
        (v, r, set) = reg.checkBinding(id, named);
        assertVerdict(v, T.Verdict.NotSatisfied);
        assertEq(set, T.RESTRICT_FULL_STOP);
        // the guardian withdraws as well: the record is released, keeping the set of the last intervener to
        // withdraw, and the adopter reopens it; no stop stands, and both clauses are satisfied
        vm.prank(guardian);
        reg.liftStop(user, subjectAgent, address(specs), specId, guardian, keccak256("closed"));
        (, r, set) = reg.checkBinding(id, clause());
        assertReason(r, T.Reason.Suspended);
        assertEq(set, T.RESTRICT_FULL_STOP, "a withdrawal never makes the record stricter or looser");
        vm.prank(user);
        reg.resume(id, keccak256("reopened"));
        (v,,) = reg.checkBinding(id, clause());
        assertVerdict(v, T.Verdict.Satisfied);
        (v,,) = reg.checkBinding(id, named);
        assertVerdict(v, T.Verdict.Satisfied);

        // a released record that the next intervener suspends starts from that suspension: it becomes the guardian's
        // with the guardian's set and document, the first intervener's withdrawn set no longer in it
        T.BindingInput memory i2 = input(keccak256("b2"));
        i2.interveners = two;
        bytes32 id2 = adoptAs(user, i2);
        vm.startPrank(rando);
        reg.suspend(id2, T.RESTRICT_NO_NEW_RISK, keccak256("mild-2"), bytes32(0));
        reg.liftStop(user, subjectAgent, address(specs), specId, rando, bytes32(0));
        vm.stopPrank();
        vm.prank(guardian);
        reg.suspend(id2, T.RESTRICT_FULL_STOP, keccak256("stop-3"), keccak256("takeover"));
        b = reg.bindingOf(id2);
        assertEq(b.suspendedBy, guardian, "the released record becomes the guardian's");
        assertEq(b.responseRef, keccak256("stop-3"), "with the guardian's document");
        assertEq(b.restrictions, T.RESTRICT_FULL_STOP, "the withdrawn set is not inherited");
        vm.prank(user);
        vm.expectRevert(ASFErrors.NotAuthorized.selector);
        reg.resume(id2, bytes32(0));
        vm.prank(guardian);
        reg.liftStop(user, subjectAgent, address(specs), specId, guardian, keccak256("closed"));
        vm.prank(user);
        reg.resume(id2, bytes32(0));
        assertEq(uint8(reg.bindingOf(id2).state), uint8(T.BindingState.Active));
    }

    function test_N79_a_root_stopped_by_a_suspend_only_guardian_recovers_without_re_adoption() public {
        // an organizer's root binding (a swarm charter, for example) with a suspend-only guardian, and a member's
        // derived binding under it
        bytes32 root = adoptAs(user, withGuardian(input(keccak256("charter")), T.RIGHT_SUSPEND));
        T.BindingInput memory m = input(keccak256("member-a"));
        m.parentBindingId = root;
        m.subjectKey = keccak256("member-a");
        bytes32 member = adoptAs(agent, m);
        vm.prank(guardian);
        reg.suspend(root, T.RESTRICT_FULL_STOP, bytes32(0), keccak256("alert"));
        (T.Verdict v, T.Reason r,) = reg.checkBinding(member, clause());
        assertVerdict(v, T.Verdict.NotSatisfied);
        assertReason(r, T.Reason.ParentNotSatisfied);
        T.BindingInput memory m2 = input(keccak256("member-b"));
        m2.parentBindingId = root;
        m2.subjectKey = keccak256("member-b");
        vm.prank(rando);
        vm.expectRevert(ASFErrors.ParentNotActive.selector);
        reg.adopt(m2);
        // the guardian withdraws, the organizer reopens the root, and no member adopts again
        vm.prank(guardian);
        reg.liftStop(user, subjectAgent, address(specs), specId, guardian, keccak256("closed"));
        vm.prank(user);
        reg.resume(root, keccak256("reopened"));
        (v,,) = reg.checkBinding(member, clause());
        assertVerdict(v, T.Verdict.Satisfied);
        bytes32 member2 = adoptAs(rando, m2);
        assertEq(reg.bindingOf(member2).depth, 1);
    }
    function test_N82_a_stop_recorded_again_does_not_hold_a_released_record() public {
        // revision 11 let a stop that the guardian recorded again, through any binding, hold a released record again
        // at its withdrawn set, so the outcome depended on whether the adopter had resumed first
        bytes32 b1 = adoptAs(user, withGuardian(input(keccak256("r1")), T.RIGHT_SUSPEND));
        bytes32 b2 = adoptAs(user, withGuardian(input(keccak256("r2")), T.RIGHT_SUSPEND));
        vm.prank(guardian);
        reg.suspend(b1, T.RESTRICT_FULL_STOP, keccak256("stop"), keccak256("alert"));
        vm.prank(guardian);
        reg.liftStop(user, subjectAgent, address(specs), specId, guardian, keccak256("closed"));
        uint256 released = vm.snapshotState();
        T.Clause memory named = clause();
        named.interveners = new T.Intervener[](1);
        named.interveners[0] = T.Intervener({account: guardian, rights: T.RIGHT_SUSPEND});

        // order A: the guardian stops again through b2 before the adopter resumes b1; b1 stays released
        vm.prank(guardian);
        reg.suspend(b2, T.RESTRICT_DERISK_ONLY, keccak256("derisk"), keccak256("again"));
        vm.prank(user);
        reg.resume(b1, keccak256("reopened"));
        bytes32 recordA = keccak256(abi.encode(reg.bindingOf(b1)));
        bytes32 stopA = keccak256(abi.encode(reg.stopOf(user, subjectAgent, address(specs), specId, guardian)));
        (T.Verdict v, T.Reason r, uint8 set) = reg.checkBinding(b1, named);
        assertVerdict(v, T.Verdict.NotSatisfied);
        assertReason(r, T.Reason.StoppedByIntervener);
        assertEq(set, T.RESTRICT_DERISK_ONLY, "the clause naming the guardian sees its current stop, not its withdrawn set");
        (v,,) = reg.checkBinding(b1, clause());
        assertVerdict(v, T.Verdict.Satisfied);

        // order B: the adopter resumes b1 first; both orders end in the same record and the same stop
        vm.revertToState(released);
        vm.prank(user);
        reg.resume(b1, keccak256("reopened"));
        vm.prank(guardian);
        reg.suspend(b2, T.RESTRICT_DERISK_ONLY, keccak256("derisk"), keccak256("again"));
        assertEq(keccak256(abi.encode(reg.bindingOf(b1))), recordA, "same record in both orders");
        assertEq(
            keccak256(abi.encode(reg.stopOf(user, subjectAgent, address(specs), specId, guardian))), stopA, "same stop"
        );
        (T.Verdict vB, T.Reason rB, uint8 setB) = reg.checkBinding(b1, named);
        assertVerdict(vB, T.Verdict.NotSatisfied);
        assertReason(rB, T.Reason.StoppedByIntervener);
        assertEq(setB, T.RESTRICT_DERISK_ONLY);

        // only a new suspension of the released record holds it again, from that suspension's set
        vm.revertToState(released);
        vm.prank(guardian);
        reg.suspend(b1, T.RESTRICT_NO_NEW_RISK, keccak256("mild"), keccak256("again"));
        T.Binding memory b = reg.bindingOf(b1);
        assertEq(b.suspendedBy, guardian);
        assertEq(b.restrictions, T.RESTRICT_NO_NEW_RISK, "the withdrawn full stop is not inherited");
        assertEq(b.responseRef, keccak256("mild"));
        vm.prank(user);
        vm.expectRevert(ASFErrors.NotAuthorized.selector);
        reg.resume(b1, bytes32(0));

        // a guardian that holds the resume right and resumes a record released from its earlier stop lifts nothing:
        // its later stop, recorded through another binding, keeps holding that binding
        bytes32 s3 = keccak256("subject-3");
        T.BindingInput memory i3 = withGuardian(input(keccak256("r3")), T.RIGHT_SUSPEND | T.RIGHT_RESUME);
        i3.subjectKey = s3;
        bytes32 b3 = adoptAs(user, i3);
        i3.salt = keccak256("r4");
        bytes32 b4 = adoptAs(user, i3);
        vm.startPrank(guardian);
        reg.suspend(b3, T.RESTRICT_FULL_STOP, bytes32(0), keccak256("3"));
        reg.liftStop(user, s3, address(specs), specId, guardian, keccak256("closed"));
        reg.suspend(b4, T.RESTRICT_DERISK_ONLY, bytes32(0), keccak256("4"));
        reg.resume(b3, keccak256("reopened"));
        vm.stopPrank();
        assertEq(reg.stopOf(user, s3, address(specs), specId, guardian).bindingId, b4, "the later stop still stands");
        vm.prank(user);
        vm.expectRevert(ASFErrors.NotAuthorized.selector);
        reg.resume(b4, bytes32(0));
    }
    function test_N83_the_adopters_own_suspension_stays_its_share_when_an_intervener_suspends_it() public {
        // revision 12 widened the adopter's own suspension by union but kept it out of the adopter's reach; revision 13
        // started the record afresh from the intervener's set, so a suspend-only intervener could narrow the adopter's
        // stop. The adopter's own suspension is now its share: an intervener's suspension keeps it, and the adopter
        // withdraws it when it chooses
        bytes32 b = adoptAs(user, withGuardian(input(keccak256("own")), T.RIGHT_SUSPEND));
        bytes32 member;
        {
            T.BindingInput memory m = input(keccak256("member"));
            m.parentBindingId = b;
            m.subjectKey = keccak256("member");
            member = adoptAs(agent, m);
        }
        bytes32 sibling = adoptAs(user, withGuardian(input(keccak256("sibling")), T.RIGHT_SUSPEND));
        T.Clause memory named = clause();
        named.interveners = new T.Intervener[](1);
        named.interveners[0] = T.Intervener({account: guardian, rights: T.RIGHT_SUSPEND});
        vm.prank(user);
        reg.suspend(b, T.RESTRICT_FULL_STOP, keccak256("own"), keccak256("own"));
        uint256 own = vm.snapshotState();

        // order A: the guardian's de-risk-only suspension lands on the adopter's own full stop. The record becomes the
        // guardian's and keeps the adopter's full stop, and so does the derived binding; a sibling the adopter
        // presents instead carries only the guardian's stop, which is the adopter's own choice
        vm.prank(guardian);
        reg.suspend(b, T.RESTRICT_DERISK_ONLY, keccak256("guardian"), keccak256("derisk"));
        {
            T.Binding memory a = reg.bindingOf(b);
            assertEq(a.suspendedBy, guardian);
            assertEq(a.restrictions, T.RESTRICT_FULL_STOP | T.RESTRICT_DERISK_ONLY, "the adopter's share stays");
            assertEq(a.responseRef, keccak256("guardian"));
            (,, uint8 setRecord) = reg.checkBinding(b, named);
            (, T.Reason rSibling, uint8 setSibling) = reg.checkBinding(sibling, named);
            assertEq(setRecord, T.RESTRICT_FULL_STOP | T.RESTRICT_DERISK_ONLY);
            assertReason(rSibling, T.Reason.StoppedByIntervener);
            assertEq(setSibling, T.RESTRICT_DERISK_ONLY, "a sibling is not touched by the adopter's share");
            (, T.Reason rMember, uint8 setMember) = reg.checkBinding(member, clause());
            assertReason(rMember, T.Reason.ParentNotSatisfied);
            assertEq(setMember, T.RESTRICT_FULL_STOP | T.RESTRICT_DERISK_ONLY, "the derived binding keeps the adopter's full stop");
        }
        // the adopter withdraws its share: the record stays the guardian's at de-risk only, like the sibling, and a
        // second resumption has nothing left to withdraw
        vm.prank(user);
        reg.resume(b, keccak256("own over"));
        bytes32 recordA = keccak256(abi.encode(reg.bindingOf(b)));
        (,, uint8 setMemberA) = reg.checkBinding(member, clause());
        assertEq(setMemberA, T.RESTRICT_DERISK_ONLY);
        vm.prank(user);
        vm.expectRevert(ASFErrors.NotAuthorized.selector);
        reg.resume(b, bytes32(0));

        // order B: the adopter resumes before the same suspension lands; both orders end in the same record
        vm.revertToState(own);
        vm.prank(user);
        reg.resume(b, keccak256("own over"));
        vm.prank(guardian);
        reg.suspend(b, T.RESTRICT_DERISK_ONLY, keccak256("guardian"), keccak256("derisk"));
        assertEq(keccak256(abi.encode(reg.bindingOf(b))), recordA, "same record in both orders");
        {
            (,, uint8 setMemberB) = reg.checkBinding(member, clause());
            assertEq(setMemberB, setMemberA);
        }

        // the adopter puts its full stop back on the record the guardian holds, and the derived binding takes it
        vm.prank(user);
        reg.suspend(b, T.RESTRICT_FULL_STOP, bytes32(0), keccak256("own again"));
        (T.Verdict vM, T.Reason rM, uint8 sM) = reg.checkBinding(member, clause());
        assertVerdict(vM, T.Verdict.NotSatisfied);
        assertReason(rM, T.Reason.ParentNotSatisfied);
        assertEq(sM, T.RESTRICT_FULL_STOP | T.RESTRICT_DERISK_ONLY);
    }

    function test_N84_every_intervener_whose_suspension_is_on_a_record_holds_it() public {
        // revision 12 let only the intervener whose suspension started a record hold it: once that one withdrew the
        // adopter could resume, and the bindings derived from a root were satisfied again while the other's stop stood
        T.Intervener[] memory two = new T.Intervener[](2);
        two[0] = T.Intervener({account: rando, rights: T.RIGHT_SUSPEND});
        two[1] = T.Intervener({account: guardian, rights: T.RIGHT_SUSPEND});
        T.BindingInput memory i = input(keccak256("root"));
        i.interveners = two;
        bytes32 root = adoptAs(user, i);
        T.BindingInput memory m = input(keccak256("member"));
        m.parentBindingId = root;
        m.subjectKey = keccak256("member");
        bytes32 member = adoptAs(agent, m);
        uint256 clean = vm.snapshotState();

        // order A: the additional intervener suspends first, the guardian widens, the first one withdraws
        vm.prank(rando);
        reg.suspend(root, T.RESTRICT_NO_NEW_RISK, keccak256("mild"), keccak256("first"));
        vm.prank(guardian);
        reg.suspend(root, T.RESTRICT_FULL_STOP, keccak256("stop"), keccak256("escalation"));
        vm.prank(rando);
        reg.liftStop(user, subjectAgent, address(specs), specId, rando, keccak256("withdrawn"));
        vm.prank(user);
        vm.expectRevert(ASFErrors.NotAuthorized.selector);
        reg.resume(root, bytes32(0));
        (T.Verdict v, T.Reason r, uint8 set) = reg.checkBinding(member, clause());
        assertVerdict(v, T.Verdict.NotSatisfied);
        assertReason(r, T.Reason.ParentNotSatisfied);
        assertEq(set, T.RESTRICT_FULL_STOP, "the guardian's suspension still holds the root and its derived binding");

        // order B: the guardian suspends first and the additional intervener widens and withdraws: the same hold and
        // the same set
        vm.revertToState(clean);
        vm.prank(guardian);
        reg.suspend(root, T.RESTRICT_FULL_STOP, keccak256("stop"), keccak256("escalation"));
        vm.prank(rando);
        reg.suspend(root, T.RESTRICT_NO_NEW_RISK, keccak256("mild"), keccak256("first"));
        vm.prank(rando);
        reg.liftStop(user, subjectAgent, address(specs), specId, rando, keccak256("withdrawn"));
        vm.prank(user);
        vm.expectRevert(ASFErrors.NotAuthorized.selector);
        reg.resume(root, bytes32(0));
        (v, r, set) = reg.checkBinding(member, clause());
        assertReason(r, T.Reason.ParentNotSatisfied);
        assertEq(set, T.RESTRICT_FULL_STOP);

        // once the guardian withdraws too, the root is released with the guardian's set, the organizer reopens it,
        // and the derived binding is satisfied without being adopted again
        vm.prank(guardian);
        reg.liftStop(user, subjectAgent, address(specs), specId, guardian, keccak256("closed"));
        (, r, set) = reg.checkBinding(member, clause());
        assertEq(set, T.RESTRICT_FULL_STOP, "a withdrawal does not reopen the root");
        vm.prank(user);
        reg.resume(root, keccak256("reopened"));
        (v,,) = reg.checkBinding(member, clause());
        assertVerdict(v, T.Verdict.Satisfied);
    }

    function test_N88_the_adopters_share_is_the_adopters_to_add_to_and_to_withdraw() public {
        // before revision 14 the adopter could not suspend a record that was not Active, so it could not tighten its
        // own binding once an intervener had suspended it, and its resumption of a record an intervener held reverted
        T.Intervener[] memory two = new T.Intervener[](2);
        two[0] = T.Intervener({account: rando, rights: T.RIGHT_SUSPEND});
        two[1] = T.Intervener({account: guardian, rights: T.RIGHT_SUSPEND | T.RIGHT_RESUME});
        T.BindingInput memory i = input(keccak256("b"));
        i.interveners = two;
        bytes32 id = adoptAs(user, i);
        // the suspend-only intervener suspends first with a mild set; the adopter adds a full stop of its own to the
        // record that intervener holds, which stays the intervener's, with the intervener's document
        vm.prank(rando);
        reg.suspend(id, T.RESTRICT_NO_NEW_RISK, keccak256("mild"), keccak256("first"));
        vm.prank(user);
        vm.expectEmit(true, true, true, true);
        emit IASFBindingRegistry.BindingStateChanged(
            id,
            T.BindingState.Suspended,
            T.BindingState.Suspended,
            T.RESTRICT_NO_NEW_RISK | T.RESTRICT_FULL_STOP,
            keccak256("mild"),
            user,
            keccak256("tighten")
        );
        reg.suspend(id, T.RESTRICT_FULL_STOP, keccak256("own"), keccak256("tighten"));
        T.Binding memory b = reg.bindingOf(id);
        assertEq(b.suspendedBy, rando);
        assertEq(b.responseRef, keccak256("mild"), "the record keeps its owner's document");
        assertEq(reg.stopOf(user, subjectAgent, address(specs), specId, user).bindingId, bytes32(0), "the adopter records no stop");
        // the intervener withdraws: the released record keeps the adopter's share and the set the intervener left
        vm.prank(rando);
        reg.liftStop(user, subjectAgent, address(specs), specId, rando, keccak256("withdrawn"));
        (,, uint8 set) = reg.checkBinding(id, clause());
        assertEq(set, T.RESTRICT_NO_NEW_RISK | T.RESTRICT_FULL_STOP);
        // the guardian's suspension starts the record afresh: the withdrawn set goes and the adopter's share stays
        vm.prank(guardian);
        reg.suspend(id, T.RESTRICT_DERISK_ONLY, keccak256("guardian"), keccak256("derisk"));
        b = reg.bindingOf(id);
        assertEq(b.suspendedBy, guardian);
        assertEq(b.restrictions, T.RESTRICT_FULL_STOP | T.RESTRICT_DERISK_ONLY);
        // the adopter withdraws its share while the guardian holds the record: the guardian's set and stop remain, and
        // a second resumption has nothing left to withdraw
        vm.prank(user);
        reg.resume(id, keccak256("own over"));
        b = reg.bindingOf(id);
        assertEq(uint8(b.state), uint8(T.BindingState.Suspended));
        assertEq(b.restrictions, T.RESTRICT_DERISK_ONLY);
        assertEq(reg.stopOf(user, subjectAgent, address(specs), specId, guardian).restrictions, T.RESTRICT_DERISK_ONLY);
        vm.prank(user);
        vm.expectRevert(ASFErrors.NotAuthorized.selector);
        reg.resume(id, bytes32(0));
        // the adopter adds to its share again; a holder of the resume right reopens the whole record, the adopter's
        // share with it, as it may reopen a record that carries only the adopter's own suspension
        vm.prank(user);
        reg.suspend(id, T.RESTRICT_SHRINK, bytes32(0), keccak256("again"));
        vm.prank(guardian);
        reg.resume(id, keccak256("reopened"));
        assertEq(uint8(reg.bindingOf(id).state), uint8(T.BindingState.Active));
        (T.Verdict v,,) = reg.checkBinding(id, clause());
        assertVerdict(v, T.Verdict.Satisfied);
        // on its own record, a further suspension by the adopter adds to its share and replaces the record's document
        // when it supplies one; termination keeps the record as it was, and the adopter cannot suspend it any more
        vm.startPrank(user);
        reg.suspend(id, T.RESTRICT_SHRINK, keccak256("own-1"), bytes32(0));
        reg.suspend(id, T.RESTRICT_ESSENTIAL_ONLY, bytes32(0), bytes32(0));
        assertEq(reg.bindingOf(id).responseRef, keccak256("own-1"));
        reg.suspend(id, T.RESTRICT_NO_NEW_RISK, keccak256("own-2"), bytes32(0));
        b = reg.bindingOf(id);
        assertEq(b.suspendedBy, user);
        assertEq(b.restrictions, T.RESTRICT_SHRINK | T.RESTRICT_ESSENTIAL_ONLY | T.RESTRICT_NO_NEW_RISK);
        assertEq(b.responseRef, keccak256("own-2"));
        reg.terminate(id, keccak256("ended"));
        vm.expectRevert(ASFErrors.InvalidState.selector);
        reg.suspend(id, T.RESTRICT_FULL_STOP, bytes32(0), bytes32(0));
        vm.stopPrank();
        assertEq(reg.bindingOf(id).restrictions, T.RESTRICT_SHRINK | T.RESTRICT_ESSENTIAL_ONLY | T.RESTRICT_NO_NEW_RISK);
    }
}
