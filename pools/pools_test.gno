package pools

import (
	"testing"

	"gno.land/p/nt/testutils/v0"
	"gno.land/p/nt/uassert/v0"
	"gno.land/r/nym-kiniapp001/kini/v0"
)

func TestPriceFollowsTheTick(t *testing.T) {
	for _, in := range []struct {
		tick int32
		want string
	}{{0, "1.00"}, {14076, "4.09"}, {-14076, "0.24"}, {6932, "2.00"}, {23027, "10.00"}} {
		uassert.Equal(t, in.want, price(in.tick))
	}
}

// The test chain has no GnoSwap pools. That must not turn into a made-up value.
func TestAMissingPoolReportsNothing(cur realm, t *testing.T) {
	testing.SetRealm(testing.NewUserRealm(testutils.TestAddress("alice")))
	for _, name := range []string{"gnot-in-gns-pool", "gns-per-gnot"} {
		if revive(func() { Report(cross(cur), name) }) == nil {
			t.Error(name, "was reported without a pool")
		}
		_, _, ok := kini.Fact("gno.land/r/nym-kiniapp001/pools/v0:" + name)
		uassert.False(t, ok, name)
	}
	uassert.AbortsWithMessage(t, cur, "no such fact: nope", func() { Report(cross(cur), "nope") })
}
