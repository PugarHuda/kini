package cafe

import (
	"strings"
	"testing"

	"gno.land/p/nt/testutils/v0"
	"gno.land/p/nt/uassert/v0"
	"gno.land/r/nym-kiniapp001/kini/v0"
)

// One call to the cafe changes the status of an article in another realm.
func TestPriceChangeReachesTheArticle(cur realm, t *testing.T) {
	testing.SetRealm(testing.NewUserRealm(testutils.TestAddress("alice")))
	id := kini.Publish(cross(cur), "Menu", "Our prices.")
	n := kini.AddClaim(cross(cur), id, "A coffee costs 25000", "gno.land/r/nym-kiniapp001/cafe/v0:coffee-price", "is", "25000", 0)

	SetPrice(cross(cur), 25000)
	uassert.Equal(t, "TRUE", kini.Status(id, n))
	SetPrice(cross(cur), 30000)
	uassert.Equal(t, "NO LONGER TRUE", kini.Status(id, n))
	uassert.True(t, strings.Contains(Render(""), "**30000**"))

	uassert.AbortsWithMessage(t, cur, "the price must be between 1 and 1000000", func() { SetPrice(cross(cur), 0) })
	uassert.Equal(t, "NO LONGER TRUE", kini.Status(id, n))
}
