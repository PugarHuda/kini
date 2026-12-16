package office

import (
	"strings"
	"testing"

	"gno.land/p/nt/testutils/v0"
	"gno.land/p/nt/uassert/v0"
	"gno.land/r/nym-kiniapp001/cafe/v0"
	"gno.land/r/nym-kiniapp001/kini/v0"
)

func TestOrdersStopWhenTheDocumentStopsBeingTrue(cur realm, t *testing.T) {
	testing.SetRealm(testing.NewUserRealm(testutils.TestAddress("alice")))
	uassert.AbortsWithMessage(t, cur, "claim 1.1 does not hold: NO DATA", func() { Order(cross(cur), 1) })

	cafe.SetPrice(cross(cur), 25000)
	uassert.Equal(t, 3, Order(cross(cur), 3))
	has(t, "**TRUE**")

	cafe.SetPrice(cross(cur), 30000) // nobody touches the office or its document
	uassert.AbortsWithMessage(t, cur, "claim 1.1 does not hold: NO LONGER TRUE", func() { Order(cross(cur), 1) })
	has(t, "**NO LONGER TRUE**")

	cafe.SetPrice(cross(cur), 28000)
	uassert.Equal(t, 5, Order(cross(cur), 2))
	for _, bad := range []int{0, -1, 21} {
		uassert.AbortsWithMessage(t, cur, "order 1 to 20 cups", func() { Order(cross(cur), bad) })
	}
}

func TestNobodyCanRewriteTheTerms(cur realm, t *testing.T) {
	testing.SetRealm(testing.NewUserRealm(testutils.TestAddress("alice")))
	uassert.AbortsWithMessage(t, cur, "only the author and the editors can change this article", func() { kini.RemoveClaim(cross(cur), terms, rule) })
}

func has(t *testing.T, want string) {
	t.Helper()
	if page := Render(""); !strings.Contains(page, want) {
		t.Errorf("missing %q in:\n%s", want, page)
	}
}
