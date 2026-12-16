package tipjar

import (
	"testing"

	"gno.land/p/nt/testutils/v0"
	"gno.land/p/nt/uassert/v0"
	"gno.land/r/nym-kiniapp001/kini/v0"
)

func TestTipReachesKini(cur realm, t *testing.T) {
	testing.SetRealm(testing.NewUserRealm(testutils.TestAddress("alice")))
	id := kini.PublishWithClaim(cross(cur), "The jar", "It fills up.", "Two tips", "gno.land/r/nym-kiniapp001/tipjar/v0:tips", "at-least", "2", 0)
	Tip(cross(cur))
	uassert.Equal(t, "NO LONGER TRUE", kini.Status(id, 1))
	Tip(cross(cur))
	uassert.Equal(t, "TRUE", kini.Status(id, 1))
}
