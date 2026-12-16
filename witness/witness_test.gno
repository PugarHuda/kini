package witness

import (
	"chain"
	"chain/banker"
	"testing"
	"time"

	"gno.land/p/nt/testutils/v0"
	"gno.land/p/nt/uassert/v0"
	"gno.land/r/nym-kiniapp001/kini/v0"
)

const self = "gno.land/r/nym-kiniapp001/witness/v0"

var (
	alice = testutils.TestAddress("alice")
	bob   = testutils.TestAddress("bob")
	judge = testutils.TestAddress("judge")
)

func coins(n int64) chain.Coins { return chain.Coins{{"ugnot", n}} }

// sendAlong stands in for the coins a wallet sends along with a call.
func sendAlong(n int64) {
	testing.SetOriginSend(coins(n))
	testing.IssueCoins(chain.PackageAddress(self), coins(n))
}

func balance(a address) int64 {
	return banker.NewReadonlyBanker().GetCoins(a).AmountOf("ugnot")
}

func fact(id int) string {
	v, _, _ := kini.Fact(self + ":s-" + itoa(id))
	return v
}

func TestUnchallengedStatementBecomesAFact(cur realm, t *testing.T) {
	testing.SetRealm(testing.NewUserRealm(alice))
	testing.SetOriginCaller(alice)
	before := balance(alice)
	sendAlong(MinBond)
	id := State(cross(cur), "Rain in Jakarta on 16 December", "yes", judge, 1)
	testing.SetOriginSend(nil)
	uassert.AbortsWithMessage(t, cur, "the challenge period is not over", func() { Settle(cross(cur), id) })
	uassert.Equal(t, "", fact(id))
	testing.SkipHeights(720) // 5 seconds each
	Settle(cross(cur), id)
	uassert.Equal(t, "yes", fact(id))
	uassert.Equal(t, before+MinBond, balance(alice))
	uassert.AbortsWithMessage(t, cur, "the challenge period is not over", func() { Settle(cross(cur), id) })

	Retract(cross(cur), id)
	uassert.Equal(t, "retracted", fact(id))
	uassert.Equal(t, before+MinBond, balance(alice)) // the bond is paid back once
	uassert.AbortsWithMessage(t, cur, "there is nothing to retract", func() { Retract(cross(cur), id) })
}

func TestJudgeSettlesAChallenge(cur realm, t *testing.T) {
	for _, upheld := range []bool{true, false} {
		testing.SetRealm(testing.NewUserRealm(alice))
		testing.SetOriginCaller(alice)
		sendAlong(MinBond)
		id := State(cross(cur), "s", "yes", judge, 1)
		testing.SetOriginSend(nil)
		uassert.AbortsWithMessage(t, cur, "the author cannot challenge", func() { challenge(cross(cur), coins(MinBond), id) })

		testing.SetRealm(testing.NewUserRealm(bob))
		testing.SetOriginCaller(bob)
		uassert.AbortsWithMessage(t, cur, "send exactly the bond of the statement", func() { challenge(cross(cur), coins(MinBond+1), id) })
		sendAlong(MinBond)
		Challenge(cross(cur), id)
		testing.SetOriginSend(nil)
		uassert.AbortsWithMessage(t, cur, "only the named judge can decide", func() { Judge(cross(cur), id, false) })

		testing.SetRealm(testing.NewUserRealm(alice))
		testing.SetOriginCaller(alice)
		uassert.AbortsWithMessage(t, cur, "there is nothing to retract", func() { Retract(cross(cur), id) })

		a, b := balance(alice), balance(bob)
		testing.SetRealm(testing.NewUserRealm(judge))
		testing.SetOriginCaller(judge)
		Judge(cross(cur), id, upheld)
		if upheld {
			uassert.Equal(t, a+2*MinBond, balance(alice))
			uassert.Equal(t, "yes", fact(id))
		} else {
			uassert.Equal(t, b+2*MinBond, balance(bob))
			uassert.Equal(t, "", fact(id))
		}
		uassert.AbortsWithMessage(t, cur, "there is nothing to decide", func() { Judge(cross(cur), id, upheld) })
	}
}

func TestSilentJudgeMeansRefunds(cur realm, t *testing.T) {
	testing.SetRealm(testing.NewUserRealm(alice))
	testing.SetOriginCaller(alice)
	a, b := balance(alice), balance(bob)
	sendAlong(MinBond)
	id := State(cross(cur), "s", "yes", judge, 1)
	testing.SetOriginSend(nil)
	testing.SetRealm(testing.NewUserRealm(bob))
	testing.SetOriginCaller(bob)
	sendAlong(MinBond)
	Challenge(cross(cur), id)
	testing.SetOriginSend(nil)
	testing.SkipHeights(int64(judgeTime/time.Second)/5 - 1)
	uassert.AbortsWithMessage(t, cur, "the challenge period is not over", func() { Settle(cross(cur), id) })
	testing.SkipHeights(1)
	Settle(cross(cur), id)
	uassert.Equal(t, a+MinBond, balance(alice))
	uassert.Equal(t, b+MinBond, balance(bob))
	uassert.Equal(t, "", fact(id))
}

func TestStateRefusesBadInput(cur realm, t *testing.T) {
	testing.SetRealm(testing.NewUserRealm(alice))
	testing.SetOriginCaller(alice)
	uassert.AbortsWithMessage(t, cur, "send a bond of 100000 to 10000000 ugnot", func() { state(cross(cur), coins(MinBond-1), "s", "v", judge, 1) })
	uassert.AbortsWithMessage(t, cur, "send a bond of 100000 to 10000000 ugnot", func() { state(cross(cur), coins(MaxBond+1), "s", "v", judge, 1) })
	sent := coins(MinBond)
	uassert.AbortsWithMessage(t, cur, "the judge must be somebody else", func() { state(cross(cur), sent, "s", "v", alice, 1) })
	uassert.AbortsWithMessage(t, cur, "the judge must be a valid address, or empty for a jury", func() { state(cross(cur), sent, "s", "v", address("x"), 1) })
	uassert.AbortsWithMessage(t, cur, "the statement and the value must each be one line of 1 to 120 bytes", func() { state(cross(cur), sent, "s", "a\nb", judge, 1) })
	uassert.AbortsWithMessage(t, cur, "leave 1 to 168 hours for a challenge", func() { state(cross(cur), sent, "s", "v", judge, 0) })
	uassert.AbortsWithMessage(t, cur, "send ugnot only", func() { state(cross(cur), chain.Coins{{"other", MinBond}}, "s", "v", judge, 1) })
}

func TestAJuryDecidesIfTheAuthorAsksForOne(cur realm, t *testing.T) {
	for _, upheld := range []bool{true, false} {
		// The author and the challenger are in the pool too, and must not be drawn.
		everyone := []address{alice, bob, testutils.TestAddress("j1"), testutils.TestAddress("j2"), testutils.TestAddress("j3")}
		for _, a := range everyone {
			testing.SetRealm(testing.NewUserRealm(a))
			testing.SetOriginCaller(a)
			sendAlong(Stake)
			Join(cross(cur))
			testing.SetOriginSend(nil)
		}
		uassert.AbortsWithMessage(t, cur, "you are in the jury pool already", func() { join(cross(cur), coins(Stake)) })

		testing.SetRealm(testing.NewUserRealm(alice))
		testing.SetOriginCaller(alice)
		sendAlong(MinBond)
		id := State(cross(cur), "s", "yes", "", 1)
		testing.SetOriginSend(nil)
		named := state(cross(cur), coins(MinBond), "s", "yes", judge, 1)
		testing.SetRealm(testing.NewUserRealm(bob))
		testing.SetOriginCaller(bob)
		challenge(cross(cur), coins(MinBond), named)
		uassert.Equal(t, 0, len(must(named).jury)) // nobody can put jurors on a judge's case
		sendAlong(MinBond)
		Challenge(cross(cur), id)
		testing.SetOriginSend(nil)
		uassert.AbortsWithMessage(t, cur, "only the drawn jurors can decide", func() { Judge(cross(cur), id, false) })
		testing.SetRealm(testing.NewUserRealm(judge))
		uassert.AbortsWithMessage(t, cur, "only the drawn jurors can decide", func() { Judge(cross(cur), id, false) })

		before := map[address]int64{}
		for _, a := range everyone {
			before[a] = balance(a)
		}
		jury := everyone[2:]
		testing.SetRealm(testing.NewUserRealm(jury[0]))
		Judge(cross(cur), id, !upheld) // outvoted
		uassert.AbortsWithMessage(t, cur, "you already voted", func() { Judge(cross(cur), id, upheld) })
		uassert.AbortsWithMessage(t, cur, "decide your open cases first", func() { Leave(cross(cur)) })
		testing.SetRealm(testing.NewUserRealm(jury[1]))
		Judge(cross(cur), id, upheld)
		testing.SetRealm(testing.NewUserRealm(jury[2]))
		Judge(cross(cur), id, upheld)

		winner, want := bob, ""
		if upheld {
			winner, want = alice, "yes"
		}
		uassert.Equal(t, want, fact(id))
		uassert.Equal(t, before[jury[0]], balance(jury[0]))
		uassert.Equal(t, before[jury[1]]+MinBond/10, balance(jury[1]))
		uassert.Equal(t, before[jury[2]]+MinBond/10, balance(jury[2]))
		uassert.Equal(t, before[winner]+2*MinBond-MinBond/5, balance(winner))

		for _, a := range everyone {
			testing.SetRealm(testing.NewUserRealm(a))
			Leave(cross(cur))
		}
		uassert.Equal(t, before[jury[0]]+Stake, balance(jury[0]))
		uassert.AbortsWithMessage(t, cur, "you are not in the jury pool", func() { Leave(cross(cur)) })
		uassert.Equal(t, 0, len(pool))
	}
}

func TestTooFewJurorsMeansRefunds(cur realm, t *testing.T) {
	testing.SetRealm(testing.NewUserRealm(alice))
	testing.SetOriginCaller(alice)
	sendAlong(MinBond)
	id := State(cross(cur), "s", "yes", "", 1)
	testing.SetOriginSend(nil)
	a, b := balance(alice), balance(bob)
	testing.SetRealm(testing.NewUserRealm(bob))
	testing.SetOriginCaller(bob)
	sendAlong(MinBond)
	Challenge(cross(cur), id)
	testing.SetOriginSend(nil)
	uassert.AbortsWithMessage(t, cur, "only the drawn jurors can decide", func() { Judge(cross(cur), id, true) })
	testing.SkipHeights(int64(judgeTime/time.Second) / 5)
	Settle(cross(cur), id)
	uassert.Equal(t, a+MinBond, balance(alice))
	uassert.Equal(t, b+MinBond, balance(bob))
}

// The tests stand in for registered names: everybody has one but "nameless".
var _ = func() bool {
	hasName = func(a address) bool { return a != testutils.TestAddress("nameless") }
	return true
}()

func TestJurorsNeedAName(cur realm, t *testing.T) {
	nameless := testutils.TestAddress("nameless")
	testing.SetRealm(testing.NewUserRealm(nameless))
	uassert.AbortsWithMessage(t, cur, "register a name at gno.land/r/sys/namereg/v0 before you join", func() { join(cross(cur), coins(Stake)) })
}

// Once a judge or a jury upheld a statement, its author cannot overturn that.
func TestADecisionCannotBeRetracted(cur realm, t *testing.T) {
	testing.SetRealm(testing.NewUserRealm(alice))
	testing.SetOriginCaller(alice)
	id := state(cross(cur), coins(MinBond), "s", "yes", judge, 1)
	testing.SetRealm(testing.NewUserRealm(bob))
	testing.SetOriginCaller(bob)
	challenge(cross(cur), coins(MinBond), id)
	testing.IssueCoins(chain.PackageAddress(self), coins(2*MinBond)) // the two bonds
	testing.SetRealm(testing.NewUserRealm(judge))
	Judge(cross(cur), id, true)
	testing.SetRealm(testing.NewUserRealm(alice))
	uassert.AbortsWithMessage(t, cur, "a challenged statement cannot be retracted", func() { Retract(cross(cur), id) })
	uassert.Equal(t, "yes", fact(id))
}

func TestNoDecisionAfterTheDeadline(cur realm, t *testing.T) {
	testing.SetRealm(testing.NewUserRealm(alice))
	testing.SetOriginCaller(alice)
	id := state(cross(cur), coins(MinBond), "s", "yes", judge, 1)
	testing.SetRealm(testing.NewUserRealm(bob))
	testing.SetOriginCaller(bob)
	challenge(cross(cur), coins(MinBond), id)
	testing.IssueCoins(chain.PackageAddress(self), coins(2*MinBond)) // the two bonds
	testing.SkipHeights(int64(judgeTime/time.Second)/5 + 1)
	testing.SetRealm(testing.NewUserRealm(judge))
	uassert.AbortsWithMessage(t, cur, "the time to decide is over", func() { Judge(cross(cur), id, true) })
	Settle(cross(cur), id)
}

// Coins sent to a call that takes none would be stuck here for good.
func TestCallsThatTakeNoCoinsRefuseThem(cur realm, t *testing.T) {
	testing.SetRealm(testing.NewUserRealm(alice))
	testing.SetOriginCaller(alice)
	id := state(cross(cur), coins(MinBond), "s", "yes", judge, 1)
	testing.SetRealm(testing.NewUserRealm(bob))
	testing.SetOriginCaller(bob)
	challenge(cross(cur), coins(MinBond), id)
	testing.IssueCoins(chain.PackageAddress(self), coins(2*MinBond)) // the two bonds
	testing.SetRealm(testing.NewUserRealm(judge))
	testing.SetOriginSend(coins(1))
	uassert.AbortsWithMessage(t, cur, "this call takes no coins", func() { Judge(cross(cur), id, true) })
	uassert.AbortsWithMessage(t, cur, "this call takes no coins", func() { Settle(cross(cur), id) })
	uassert.AbortsWithMessage(t, cur, "this call takes no coins", func() { Retract(cross(cur), id) })
	uassert.AbortsWithMessage(t, cur, "this call takes no coins", func() { Leave(cross(cur)) })
	testing.SetOriginSend(nil)
}
