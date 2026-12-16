package pledge

import (
	"chain"
	"chain/banker"
	"strings"
	"testing"

	"gno.land/p/nt/testutils/v0"
	"gno.land/p/nt/uassert/v0"
	"gno.land/r/nym-kiniapp001/kini/v0"
)

const self = "gno.land/r/nym-kiniapp001/pledge/v0"

var (
	alice = testutils.TestAddress("alice")
	bob   = testutils.TestAddress("bob")
)

func coins(n int64) chain.Coins { return chain.Coins{{"ugnot", n}} }

func sendAlong(n int64) {
	testing.SetOriginSend(coins(n))
	testing.IssueCoins(chain.PackageAddress(self), coins(n))
}

func balance(a address) int64 { return banker.NewReadonlyBanker().GetCoins(a).AmountOf("ugnot") }

func ref(article, n int) string { return num(int64(article)) + "." + num(int64(n)) }

func TestPaysWhenTheClaimBecomesTrue(cur realm, t *testing.T) {
	testing.SetRealm(testing.NewCodeRealm("gno.land/r/test/goal"))
	kini.Record(cross(cur), "users", "5")
	article := kini.Publish(cross(cur), "Goal", "Some text.")
	claim := kini.AddClaim(cross(cur), article, "Ten users", "gno.land/r/test/goal:users", "at-least", "10", 0)

	testing.SetRealm(testing.NewUserRealm(alice))
	testing.SetOriginCaller(alice)
	sendAlong(Min)
	id := Lock(cross(cur), bob, article, claim, 1)
	// Coins sent to a call that takes none would be stuck here for good.
	uassert.AbortsWithMessage(t, cur, "this call takes no coins", func() { Release(cross(cur), id) })
	uassert.AbortsWithMessage(t, cur, "this call takes no coins", func() { Refund(cross(cur), id) })
	testing.SetOriginSend(nil)
	uassert.AbortsWithMessage(t, cur, "claim "+ref(article, claim)+" does not hold: NO LONGER TRUE", func() { Release(cross(cur), id) })
	uassert.AbortsWithMessage(t, cur, "the time is not up", func() { Refund(cross(cur), id) })
	if !strings.Contains(Render(""), "locked") {
		t.Error("the pledge is not listed")
	}

	testing.SetRealm(testing.NewCodeRealm("gno.land/r/test/goal"))
	kini.Record(cross(cur), "users", "10")
	before := balance(bob)
	testing.SetRealm(testing.NewUserRealm(alice))
	Release(cross(cur), id)
	uassert.Equal(t, before+Min, balance(bob))
	uassert.AbortsWithMessage(t, cur, "the pledge is closed", func() { Release(cross(cur), id) })
	testing.SkipHeights(720) // 5 seconds each
	uassert.AbortsWithMessage(t, cur, "the pledge is closed", func() { Refund(cross(cur), id) })
	uassert.AbortsWithMessage(t, cur, "the claim is already TRUE", func() { lock(cross(cur), coins(Min), bob, article, claim, 1) })
}

func TestGoesBackWhenTheTimeIsUp(cur realm, t *testing.T) {
	testing.SetRealm(testing.NewUserRealm(alice))
	testing.SetOriginCaller(alice)
	article := kini.Publish(cross(cur), "Never", "Some text.")
	claim := kini.AddClaim(cross(cur), article, "x", "gno.land/r/test/never:n", "is", "1", 0)
	before := balance(alice)
	sendAlong(Max)
	id := Lock(cross(cur), bob, article, claim, 1)
	testing.SetOriginSend(nil)
	testing.SkipHeights(720)
	uassert.AbortsWithMessage(t, cur, "the time is up", func() { Release(cross(cur), id) })
	Refund(cross(cur), id)
	uassert.Equal(t, before+Max, balance(alice))
	uassert.AbortsWithMessage(t, cur, "the pledge is closed", func() { Refund(cross(cur), id) })

	limits := "send 100000 to 10000000 ugnot and nothing else"
	for _, bad := range []chain.Coins{nil, coins(Min - 1), coins(Max + 1), {{"other", Min}}, {{"other", 1}, {"ugnot", Min}}} {
		uassert.AbortsWithMessage(t, cur, limits, func() { lock(cross(cur), bad, bob, article, claim, 1) })
	}
	uassert.AbortsWithMessage(t, cur, "no such claim", func() { lock(cross(cur), coins(Min), bob, 9999, 1, 1) })
	uassert.AbortsWithMessage(t, cur, "the payee must be a valid address", func() { lock(cross(cur), coins(Min), address("x"), article, claim, 1) })
	uassert.AbortsWithMessage(t, cur, "lock for 1 to 2160 hours", func() { lock(cross(cur), coins(Min), bob, article, claim, 0) })
}
