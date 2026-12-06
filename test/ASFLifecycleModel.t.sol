// SPDX-License-Identifier: CC0-1.0
pragma solidity ^0.8.20;

import {ASFBase} from "./ASFBase.t.sol";
import {ASFTypes as T} from "asf/ASFTypes.sol";

/// Test group 2b — the lifecycle against an independent model of Section 8.
/// Random sequences of suspensions, resumptions, terminations and lifts by the adopter and two interveners, over two
/// sibling bindings and a binding derived from the first, are applied to the registry and to a plain model of the
/// rules. After every step the records, the stops, the check results for a clause that names no intervener and for
/// one that names both, and the derived binding's result must agree, and so must whether each call was accepted.
/// Two properties are also checked on the registry itself. After every accepted suspension, every suspended record
/// still carries, in the set its checks return and in the set its derived binding returns, the adopter's share and
/// the sets of the interveners that held it before, and no check that failed before passes: a suspension never works
/// as a resumption, not even a partial one. And at random steps, from the same state, an intervener's suspension
/// followed by the adopter's resumption and the adopter's resumption followed by the same suspension must end alike,
/// whichever of the calls revert.
contract ASFLifecycleModelTest is ASFBase {
    uint8 internal constant ACTIVE = 1;
    uint8 internal constant SUSPENDED = 2;
    uint8 internal constant TERMINATED = 3;
    uint256 internal constant STEPS = 40;

    struct MRecord {
        uint8 state;
        address owner; // suspendedBy
        bytes32 doc; // responseRef
        uint8 recorded; // restrictions as stored
        uint64 start; // how many times the record's suspension has started
        uint8 share; // the adopter's share: its own suspensions since the record was last Active
    }

    struct MHold {
        bool has;
        uint8 set;
        uint64 epoch; // the intervener's stop epoch when the hold was recorded
        uint64 start; // the record's start it belongs to
    }

    struct MStop {
        bool standing;
        uint8 set;
        bytes32 doc;
        uint8 rec; // the record of the latest recording
        uint64 epoch; // lifts so far
    }

    bytes32[2] internal ids;
    bytes32 internal member;
    address[2] internal xs;
    uint8[2][2] internal rights; // rights[record][intervener]
    MRecord[2] internal recs;
    MHold[2][2] internal holds; // holds[record][intervener]
    MStop[2] internal stops;
    mapping(uint256 => mapping(uint64 => uint64)) internal liftSeqs;
    uint64 internal liftCount;

    function setUp() public override {
        super.setUp();
        xs[0] = guardian;
        xs[1] = rando;
        rights[0][0] = T.RIGHT_SUSPEND | T.RIGHT_RESUME;
        rights[0][1] = T.RIGHT_SUSPEND;
        rights[1][0] = T.RIGHT_SUSPEND;
        rights[1][1] = T.RIGHT_SUSPEND | T.RIGHT_RESUME;
        for (uint256 r = 0; r < 2; r++) {
            T.BindingInput memory i = input(keccak256(abi.encode("model", r)));
            i.interveners = new T.Intervener[](2);
            i.interveners[0] = T.Intervener({account: xs[0], rights: rights[r][0]});
            i.interveners[1] = T.Intervener({account: xs[1], rights: rights[r][1]});
            ids[r] = adoptAs(user, i);
            recs[r].state = ACTIVE;
        }
        T.BindingInput memory m = input(keccak256("model-member"));
        m.parentBindingId = ids[0];
        m.subjectKey = keccak256("model-member");
        member = adoptAs(agent, m);
    }

    function testFuzz_N86_the_lifecycle_matches_its_model(uint256 seed) public {
        for (uint256 k = 0; k < STEPS; k++) {
            uint256 rnd = uint256(keccak256(abi.encode(seed, k)));
            if ((rnd >> 200) % 4 == 0) checkResumptionOrder(rnd);
            step(rnd);
            compareAll();
        }
    }

    // ------------------------------------------------------------------------------------------ the model

    function live(uint256 r, uint256 x) internal view returns (bool) {
        MHold storage h = holds[r][x];
        return h.has && h.start == recs[r].start && stops[x].standing && stops[x].epoch == h.epoch;
    }

    function held(uint256 r) internal view returns (bool) {
        return live(r, 0) || live(r, 1);
    }

    /// What the adopter and the interveners hold a suspended record with: the adopter's share and the sets of the
    /// interveners that hold it.
    function standing(uint256 r) internal view returns (uint8 set) {
        set = recs[r].share;
        for (uint256 x = 0; x < 2; x++) {
            if (live(r, x)) set |= holds[r][x].set;
        }
    }

    /// The record's set (Section 8.1): the adopter's share, together with the union of the holders' sets while held
    /// and, once released, the set of the last holder to withdraw.
    function recordSet(uint256 r) internal view returns (uint8 set) {
        MRecord storage rec = recs[r];
        if (rec.owner == user) return rec.share;
        bool any;
        uint64 lastSeq;
        uint8 lastSet;
        for (uint256 x = 0; x < 2; x++) {
            MHold storage h = holds[r][x];
            if (!h.has || h.start != rec.start) continue;
            if (live(r, x)) {
                set |= h.set;
                any = true;
            } else {
                uint64 seq = liftSeqs[x][h.epoch];
                if (seq > lastSeq) {
                    lastSeq = seq;
                    lastSet = h.set;
                }
            }
        }
        if (!any) set = lastSeq != 0 ? lastSet : rec.recorded;
        set |= rec.share;
    }

    function standingStops() internal view returns (uint8 set, bool any) {
        for (uint256 x = 0; x < 2; x++) {
            if (stops[x].standing) {
                set |= stops[x].set;
                any = true;
            }
        }
    }

    function recordStopInModel(uint256 x, uint256 r, uint8 set, bytes32 doc) internal {
        MStop storage st = stops[x];
        if (!st.standing) {
            st.standing = true;
            st.set = set;
            st.doc = doc;
        } else {
            st.set |= set;
            if (doc != bytes32(0)) st.doc = doc;
        }
        st.rec = uint8(r);
    }

    function liftInModel(uint256 x) internal {
        MStop storage st = stops[x];
        st.standing = false;
        st.set = 0;
        st.doc = bytes32(0);
        liftCount++;
        liftSeqs[x][st.epoch] = liftCount;
        st.epoch++;
    }

    function clearRecord(uint256 r) internal {
        MRecord storage rec = recs[r];
        rec.state = ACTIVE;
        rec.owner = address(0);
        rec.doc = bytes32(0);
        rec.recorded = 0;
        rec.share = 0;
    }

    // ------------------------------------------------------------------------------------------ the steps

    function step(uint256 rnd) internal {
        uint256 op = rnd % 17;
        uint256 r = (rnd >> 8) % 2;
        uint8 set = uint8((rnd >> 16) % 31) + 1;
        bytes32 doc = (rnd >> 24) % 3 == 0 ? bytes32(0) : keccak256(abi.encode("doc", rnd));
        if (op < 2) suspensionStep(true, 0, r, set, doc);
        else if (op < 4) userResume(r);
        else if (op == 4) {
            if ((rnd >> 40) % 6 == 0) userTerminate(r);
            else userResume(r);
        } else if (op < 8) suspensionStep(false, 0, r, set, doc);
        else if (op < 11) suspensionStep(false, 1, r, set, doc);
        else if (op < 12) interResume(0, r);
        else if (op < 13) interResume(1, r);
        else if (op < 15) interLift(0);
        else interLift(1);
    }

    /// A suspension by the adopter or an intervener, with the no-narrowing property checked on the registry.
    function suspensionStep(bool byAdopter, uint256 x, uint256 r, uint8 set, bytes32 doc) internal {
        uint8[2] memory stood;
        bool[5] memory failed;
        for (uint256 q = 0; q < 2; q++) {
            if (recs[q].state == SUSPENDED) stood[q] = standing(q);
        }
        failedChecks(failed);
        if (byAdopter) userSuspend(r, set, doc);
        else interSuspend(x, r, set, doc);
        for (uint256 q = 0; q < 2; q++) {
            if (recs[q].state != SUSPENDED) continue;
            (,, uint8 got) = reg.checkBinding(ids[q], clause());
            assertEq(got & stood[q], stood[q], "a suspension never narrows what a record is held with");
        }
        if (recs[0].state == SUSPENDED) {
            (,, uint8 gotMember) = reg.checkBinding(member, clause());
            assertEq(gotMember & stood[0], stood[0], "nor what its derived binding takes from it");
        }
        bool[5] memory later;
        failedChecks(later);
        for (uint256 k = 0; k < 5; k++) {
            if (failed[k]) assertTrue(later[k], "a suspension never makes a check pass");
        }
    }

    /// Which of the checks the model compares fail: each sibling for the clause naming nobody and for the clause
    /// naming both interveners, and the derived binding.
    function failedChecks(bool[5] memory out) internal view {
        for (uint256 q = 0; q < 2; q++) {
            (T.Verdict v,,) = reg.checkBinding(ids[q], clause());
            (T.Verdict v2,,) = reg.checkBinding(ids[q], bothNamed());
            out[2 * q] = v != T.Verdict.Satisfied;
            out[2 * q + 1] = v2 != T.Verdict.Satisfied;
        }
        (T.Verdict mv,,) = reg.checkBinding(member, clause());
        out[4] = mv != T.Verdict.Satisfied;
    }

    function userSuspend(uint256 r, uint8 set, bytes32 doc) internal {
        bool valid = recs[r].state != TERMINATED;
        vm.prank(user);
        bool ok;
        try reg.suspend(ids[r], set, doc, bytes32(0)) {
            ok = true;
        } catch {}
        assertEq(ok, valid, "adopter's suspension accepted as the model says");
        if (!valid) return;
        MRecord storage rec = recs[r];
        if (rec.state == ACTIVE) {
            rec.state = SUSPENDED;
            rec.owner = user;
            rec.doc = doc;
            rec.recorded = set;
            rec.start++;
            rec.share = set;
        } else {
            uint8 liveSet = recordSet(r);
            rec.share |= set;
            rec.recorded = liveSet | set;
            if (rec.owner == user && doc != bytes32(0)) rec.doc = doc;
        }
    }

    function userResume(uint256 r) internal {
        bool valid = recs[r].state == SUSPENDED && (!held(r) || recs[r].share != 0);
        vm.prank(user);
        bool ok;
        try reg.resume(ids[r], bytes32(0)) {
            ok = true;
        } catch {}
        assertEq(ok, valid, "adopter's resumption accepted as the model says");
        if (!valid) return;
        if (held(r)) {
            recs[r].share = 0;
            recs[r].recorded = recordSet(r);
        } else {
            clearRecord(r);
        }
    }

    function userTerminate(uint256 r) internal {
        bool valid = recs[r].state != TERMINATED;
        vm.prank(user);
        bool ok;
        try reg.terminate(ids[r], bytes32(0)) {
            ok = true;
        } catch {}
        assertEq(ok, valid, "termination accepted as the model says");
        if (valid) recs[r].state = TERMINATED;
    }

    function interSuspend(uint256 x, uint256 r, uint8 set, bytes32 doc) internal {
        vm.prank(xs[x]);
        bool ok;
        try reg.suspend(ids[r], set, doc, bytes32(0)) {
            ok = true;
        } catch {}
        assertTrue(ok, "an intervener's suspension is never blocked");
        MRecord storage rec = recs[r];
        if (rec.state == ACTIVE) {
            rec.state = SUSPENDED;
            rec.owner = xs[x];
            rec.doc = doc;
            rec.recorded = set;
            rec.start++;
            holds[r][x] = MHold(true, set, stops[x].epoch, rec.start);
        } else if (rec.state == SUSPENDED) {
            if (held(r)) {
                uint8 liveSet = recordSet(r);
                bool mine = live(r, x);
                holds[r][x] = MHold(true, mine ? holds[r][x].set | set : set, stops[x].epoch, rec.start);
                rec.recorded = liveSet | set;
                if (rec.owner == xs[x] && doc != bytes32(0)) rec.doc = doc;
            } else {
                // a fresh start keeps the adopter's share and drops the set the withdrawn holders left
                rec.start++;
                holds[r][x] = MHold(true, set, stops[x].epoch, rec.start);
                rec.owner = xs[x];
                rec.doc = doc;
                rec.recorded = rec.share | set;
            }
        }
        recordStopInModel(x, r, set, doc);
    }

    function interResume(uint256 x, uint256 r) internal {
        bool valid = rights[r][x] & T.RIGHT_RESUME != 0 && recs[r].state == SUSPENDED;
        vm.prank(xs[x]);
        bool ok;
        try reg.resume(ids[r], bytes32(0)) {
            ok = true;
        } catch {}
        assertEq(ok, valid, "intervener's resumption accepted as the model says");
        if (!valid) return;
        if (recs[r].owner == xs[x] && live(r, x)) liftInModel(x);
        clearRecord(r);
    }

    function interLift(uint256 x) internal {
        bool valid = stops[x].standing;
        vm.prank(xs[x]);
        bool ok;
        try reg.liftStop(user, subjectAgent, address(specs), specId, xs[x], bytes32(0)) {
            ok = true;
        } catch {}
        assertEq(ok, valid, "lift accepted as the model says");
        if (valid) liftInModel(x);
    }

    // ------------------------------------------------------------------------------------------ comparisons

    function bothNamed() internal view returns (T.Clause memory c) {
        c = clause();
        c.interveners = new T.Intervener[](2);
        c.interveners[0] = T.Intervener({account: xs[0], rights: T.RIGHT_SUSPEND});
        c.interveners[1] = T.Intervener({account: xs[1], rights: T.RIGHT_SUSPEND});
    }

    function compareAll() internal view {
        compareRecord(0);
        compareRecord(1);
        compareStops();
        compareMember();
    }

    function compareRecord(uint256 r) internal view {
        T.Binding memory b = reg.bindingOf(ids[r]);
        MRecord storage rec = recs[r];
        assertEq(uint8(b.state), rec.state, "state");
        if (rec.state == ACTIVE) {
            assertEq(b.restrictions, 0);
            assertEq(b.suspendedBy, address(0));
            assertEq(b.responseRef, bytes32(0));
        } else {
            assertEq(b.restrictions, rec.recorded, "stored set");
            assertEq(b.suspendedBy, rec.owner, "suspendedBy");
            assertEq(b.responseRef, rec.doc, "document");
        }
        (T.Verdict v, T.Reason why, uint8 set) = reg.checkBinding(ids[r], clause());
        (T.Verdict v2, T.Reason why2, uint8 set2) = reg.checkBinding(ids[r], bothNamed());
        (uint8 st, bool anyStop) = standingStops();
        if (rec.state == ACTIVE) {
            assertEq(uint8(v), uint8(T.Verdict.Satisfied));
            if (anyStop) {
                assertEq(uint8(why2), uint8(T.Reason.StoppedByIntervener));
                assertEq(set2, st, "stops in force");
            } else {
                assertEq(uint8(v2), uint8(T.Verdict.Satisfied));
            }
        } else if (rec.state == SUSPENDED) {
            uint8 rs = recordSet(r);
            assertEq(uint8(why), uint8(T.Reason.Suspended));
            assertEq(set, rs, "record's set in force");
            assertEq(uint8(why2), uint8(T.Reason.Suspended));
            assertEq(set2, rs | st, "record's set and the named stops");
        } else {
            assertEq(uint8(why), uint8(T.Reason.Terminated));
            assertEq(set, 0);
            assertEq(uint8(why2), uint8(T.Reason.Terminated));
        }
    }

    function compareStops() internal view {
        for (uint256 x = 0; x < 2; x++) {
            T.Stop memory s = reg.stopOf(user, subjectAgent, address(specs), specId, xs[x]);
            if (stops[x].standing) {
                assertEq(s.bindingId, ids[stops[x].rec], "stop binding");
                assertEq(s.restrictions, stops[x].set, "stop set");
                assertEq(s.responseRef, stops[x].doc, "stop document");
            } else {
                assertEq(s.bindingId, bytes32(0), "no stop");
            }
        }
    }

    function compareMember() internal view {
        (T.Verdict v, T.Reason why, uint8 set) = reg.checkBinding(member, clause());
        if (recs[0].state == ACTIVE) {
            assertEq(uint8(v), uint8(T.Verdict.Satisfied));
        } else if (recs[0].state == SUSPENDED) {
            assertEq(uint8(why), uint8(T.Reason.ParentNotSatisfied));
            assertEq(set, recordSet(0), "derived binding takes the parent's set");
        } else {
            assertEq(uint8(why), uint8(T.Reason.ParentNotSatisfied));
            assertEq(set, 0);
        }
    }

    // ------------------------------------------------------------------------------- order of the resumption

    /// An intervener's suspension followed by the adopter's resumption must leave the same records, stops and results
    /// as the adopter's resumption followed by the same suspension, in every state and whichever calls revert. On a
    /// record that no intervener holds and that carries no share of the adopter, this is the order independence of
    /// revision 12: the suspension leaves the same record whether or not the adopter resumed first.
    function checkResumptionOrder(uint256 rnd) internal {
        uint256 r = (rnd >> 100) % 2;
        uint256 x = (rnd >> 108) % 2;
        uint8 set = uint8((rnd >> 116) % 31) + 1;
        bytes32 doc = (rnd >> 124) % 3 == 0 ? bytes32(0) : keccak256(abi.encode("order", rnd));
        uint256 snap = vm.snapshotState();
        vm.prank(xs[x]);
        reg.suspend(ids[r], set, doc, bytes32(0));
        vm.prank(user);
        try reg.resume(ids[r], bytes32(0)) {} catch {}
        bytes32 a = observe();
        vm.revertToState(snap);
        vm.prank(user);
        try reg.resume(ids[r], bytes32(0)) {} catch {}
        vm.prank(xs[x]);
        reg.suspend(ids[r], set, doc, bytes32(0));
        bytes32 b = observe();
        vm.revertToState(snap);
        assertEq(a, b, "the adopter's resumption and an intervener's suspension end alike in either order");
    }

    function observe() internal view returns (bytes32) {
        bytes memory acc;
        for (uint256 r = 0; r < 2; r++) {
            (T.Verdict v, T.Reason why, uint8 set) = reg.checkBinding(ids[r], clause());
            (T.Verdict v2, T.Reason why2, uint8 set2) = reg.checkBinding(ids[r], bothNamed());
            acc = abi.encode(acc, reg.bindingOf(ids[r]), v, why, set, v2, why2, set2);
        }
        for (uint256 x = 0; x < 2; x++) {
            acc = abi.encode(acc, reg.stopOf(user, subjectAgent, address(specs), specId, xs[x]));
        }
        (T.Verdict mv, T.Reason mwhy, uint8 mset) = reg.checkBinding(member, clause());
        return keccak256(abi.encode(acc, mv, mwhy, mset));
    }
}
