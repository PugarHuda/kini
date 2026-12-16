package witness

import (
	"chain"
	"chain/banker"
	"strings"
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
	three = []address{testutils.TestAddress("j1"), testutils.TestAddress("j2"), testutils.TestAddress("j3")}
)

func list(judges []address) string {
	out := []string{}
	for _, a := range judges {
		out = append(out, a.String())
	}
	return strings.Join(out, ", ")
}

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
	id := State(cross(cur), "Rain in Jakarta on 16 December", "yes", judge.String(), 1)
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
		id := State(cross(cur), "s", "yes", judge.String(), 1)
		testing.SetOriginSend(nil)
		uassert.AbortsWithMessage(t, cur, "the author cannot challenge", func() { challenge(cross(cur), coins(MinBond), id) })

		testing.SetRealm(testing.NewUserRealm(bob))
		testing.SetOriginCaller(bob)
		uassert.AbortsWithMessage(t, cur, "send exactly the bond of the statement", func() { challenge(cross(cur), coins(MinBond+1), id) })
		sendAlong(MinBond)
		Challenge(cross(cur), id)
		testing.SetOriginSend(nil)
		uassert.AbortsWithMessage(t, cur, "only a named judge can decide", func() { Judge(cross(cur), id, false) })

		testing.SetRealm(testing.NewUserRealm(alice))
		testing.SetOriginCaller(alice)
		uassert.AbortsWithMessage(t, cur, "there is nothing to retract", func() { Retract(cross(cur), id) })

		a, b := balance(alice), balance(bob)
		testing.SetRealm(testing.NewUserRealm(judge))
		testing.SetOriginCaller(judge)
		Judge(cross(cur), id, upheld)
		if upheld {
			uassert.Equal(t, a+2*MinBond-MinBond/5, balance(alice))
			uassert.Equal(t, "yes", fact(id))
		} else {
			uassert.Equal(t, b+2*MinBond-MinBond/5, balance(bob))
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
	id := State(cross(cur), "s", "yes", judge.String(), 1)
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
	uassert.AbortsWithMessage(t, cur, "send a bond of 100000 to 10000000 ugnot", func() { state(cross(cur), coins(MinBond-1), "s", "v", judge.String(), 1) })
	uassert.AbortsWithMessage(t, cur, "send a bond of 100000 to 10000000 ugnot", func() { state(cross(cur), coins(MaxBond+1), "s", "v", judge.String(), 1) })
	sent := coins(MinBond)
	uassert.AbortsWithMessage(t, cur, "the judges must be other people", func() { state(cross(cur), sent, "s", "v", alice.String(), 1) })
	uassert.AbortsWithMessage(t, cur, "every judge must be a valid address", func() { state(cross(cur), sent, "s", "v", "", 1) })
	uassert.AbortsWithMessage(t, cur, "a judge is listed twice", func() { state(cross(cur), sent, "s", "v", list([]address{judge, bob, bob}), 1) })
	uassert.AbortsWithMessage(t, cur, "name 1, 3 or 5 judges", func() { state(cross(cur), sent, "s", "v", list([]address{judge, bob}), 1) })
	uassert.AbortsWithMessage(t, cur, "the statement and the value must each be one line of 1 to 120 bytes", func() { state(cross(cur), sent, "s", "a\nb", judge.String(), 1) })
	uassert.AbortsWithMessage(t, cur, "leave 1 to 168 hours for a challenge", func() { state(cross(cur), sent, "s", "v", judge.String(), 0) })
	uassert.AbortsWithMessage(t, cur, "send ugnot only", func() { state(cross(cur), chain.Coins{{"other", MinBond}}, "s", "v", judge.String(), 1) })
}

func TestMostOfThreeJudgesDecide(cur realm, t *testing.T) {
	for _, upheld := range []bool{true, false} {
		testing.SetRealm(testing.NewUserRealm(alice))
		id := state(cross(cur), coins(MinBond), "s", "yes", list(three), 1)
		testing.SetRealm(testing.NewUserRealm(three[0]))
		uassert.AbortsWithMessage(t, cur, "a judge cannot challenge", func() { challenge(cross(cur), coins(MinBond), id) })
		testing.SetRealm(testing.NewUserRealm(bob))
		challenge(cross(cur), coins(MinBond), id)
		testing.IssueCoins(chain.PackageAddress(self), coins(2*MinBond)) // the two bonds
		uassert.AbortsWithMessage(t, cur, "only a named judge can decide", func() { Judge(cross(cur), id, true) })

		before := map[address]int64{}
		for _, a := range append([]address{alice, bob}, three...) {
			before[a] = balance(a)
		}
		testing.SetRealm(testing.NewUserRealm(three[0]))
		Judge(cross(cur), id, !upheld) // outvoted
		uassert.AbortsWithMessage(t, cur, "you already voted", func() { Judge(cross(cur), id, upheld) })
		testing.SetRealm(testing.NewUserRealm(three[1]))
		Judge(cross(cur), id, upheld)
		uassert.Equal(t, "", fact(id))
		testing.SetRealm(testing.NewUserRealm(three[2]))
		Judge(cross(cur), id, upheld)

		winner, want := bob, ""
		if upheld {
			winner, want = alice, "yes"
		}
		uassert.Equal(t, want, fact(id))
		uassert.Equal(t, before[three[0]], balance(three[0]))
		uassert.Equal(t, before[three[1]]+MinBond/10, balance(three[1]))
		uassert.Equal(t, before[three[2]]+MinBond/10, balance(three[2]))
		uassert.Equal(t, before[winner]+2*MinBond-MinBond/5, balance(winner))
	}
}

// Once the judges upheld a statement, its author cannot overturn that.
func TestADecisionCannotBeRetracted(cur realm, t *testing.T) {
	testing.SetRealm(testing.NewUserRealm(alice))
	testing.SetOriginCaller(alice)
	id := state(cross(cur), coins(MinBond), "s", "yes", judge.String(), 1)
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
	id := state(cross(cur), coins(MinBond), "s", "yes", judge.String(), 1)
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
	id := state(cross(cur), coins(MinBond), "s", "yes", judge.String(), 1)
	testing.SetRealm(testing.NewUserRealm(bob))
	testing.SetOriginCaller(bob)
	challenge(cross(cur), coins(MinBond), id)
	testing.IssueCoins(chain.PackageAddress(self), coins(2*MinBond)) // the two bonds
	testing.SetRealm(testing.NewUserRealm(judge))
	testing.SetOriginSend(coins(1))
	uassert.AbortsWithMessage(t, cur, "this call takes no coins", func() { Judge(cross(cur), id, true) })
	uassert.AbortsWithMessage(t, cur, "this call takes no coins", func() { Settle(cross(cur), id) })
	uassert.AbortsWithMessage(t, cur, "this call takes no coins", func() { Retract(cross(cur), id) })
	testing.SetOriginSend(nil)
}

// owed is what the realm must be able to pay back at any moment.
func owed() int64 {
	sum := int64(0)
	statements.Iterate("", "", func(_ string, v any) bool {
		switch s := v.(*statement); s.state {
		case open:
			sum += s.bond
		case challenged:
			sum += 2 * s.bond
		}
		return false
	})
	return sum
}

// TestTheRealmAlwaysHoldsWhatItOwes makes hundreds of random calls, right and
// wrong ones, and checks after each that no coin was lost or made up.
func TestTheRealmAlwaysHoldsWhatItOwes(cur realm, t *testing.T) {
	seed := uint64(20261216)
	next := func(n int) int {
		seed = seed*6364136223846793005 + 1442695040888963407
		return int((seed >> 33) % uint64(n))
	}
	at := chain.PackageAddress(self)
	if short := owed() - balance(at); short > 0 { // other tests posted bonds without coins
		testing.IssueCoins(at, coins(short))
	}
	spare, did := balance(at)-owed(), map[string]int{}
	everyone := append([]address{alice, bob, judge}, three...)
	for i := 0; i < 900; i++ {
		testing.SetRealm(testing.NewUserRealm(everyone[next(len(everyone))]))
		testing.SetOriginSend(nil)
		id, send, call, f := statements.Size()-next(5), int64(0), "", func() {}
		switch next(7) {
		case 0:
			send = MinBond + int64(next(1000))
			judges := list([]address{judge})
			if next(3) > 0 {
				judges = list(three)
			}
			call, f = "state", func() { state(cross(cur), coins(send), "s", "v", judges, 24) }
		case 1, 2:
			if s, ok := statements.Get(key(id)).(*statement); ok {
				send = s.bond
			}
			call, f = "challenge", func() { challenge(cross(cur), coins(send), id) }
		case 3, 4:
			vote := next(2) == 0
			statements.ReverseIterate("", "", func(_ string, v any) bool { // a case that waits, if there is one
				s := v.(*statement)
				if s.state != challenged || next(3) == 0 {
					return false
				}
				id = s.id
				return true
			})
			if s, ok := statements.Get(key(id)).(*statement); ok {
				testing.SetRealm(testing.NewUserRealm(s.judges[next(len(s.judges))]))
			}
			call, f = "judge", func() { Judge(cross(cur), id, vote) }
		case 5:
			call, f = "retract", func() { Retract(cross(cur), id) }
		case 6:
			testing.SkipHeights(int64(next(12000)))
			call, f = "settle", func() { Settle(cross(cur), id) }
		}
		if revive(f) == nil {
			did[call]++
			if send > 0 {
				testing.IssueCoins(at, coins(send))
			}
		}
		if got := balance(at) - owed(); got != spare {
			t.Fatalf("after call %d (%s) the realm holds %d more than it owes, want %d", i, call, got, spare)
		}
	}
	ended := map[string]int{}
	statements.Iterate("", "", func(_ string, v any) bool {
		ended[v.(*statement).state]++
		return false
	})
	for _, state := range []string{accepted, rejected, refunded, retracted} {
		if ended[state] < 2 {
			t.Errorf("too few statements ended %q for this to say much: %v, %v", state, ended, did)
		}
	}
}
