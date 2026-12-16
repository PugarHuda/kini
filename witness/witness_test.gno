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
		uassert.AbortsWithMessage(t, cur, "the author cannot challenge", func() { challenge(cross(cur), coins(MinBond), id) })

		testing.SetRealm(testing.NewUserRealm(bob))
		testing.SetOriginCaller(bob)
		uassert.AbortsWithMessage(t, cur, "send exactly the bond of the statement", func() { challenge(cross(cur), coins(MinBond+1), id) })
		sendAlong(MinBond)
		Challenge(cross(cur), id)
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
	testing.SetRealm(testing.NewUserRealm(bob))
	testing.SetOriginCaller(bob)
	sendAlong(MinBond)
	Challenge(cross(cur), id)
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
	uassert.AbortsWithMessage(t, cur, "the judge must be a valid address", func() { state(cross(cur), sent, "s", "v", address("x"), 1) })
	uassert.AbortsWithMessage(t, cur, "the statement and the value must each be one line of 1 to 120 bytes", func() { state(cross(cur), sent, "s", "a\nb", judge, 1) })
	uassert.AbortsWithMessage(t, cur, "leave 1 to 168 hours for a challenge", func() { state(cross(cur), sent, "s", "v", judge, 0) })
	uassert.AbortsWithMessage(t, cur, "send ugnot only", func() { state(cross(cur), chain.Coins{{"other", MinBond}}, "s", "v", judge, 1) })
}
