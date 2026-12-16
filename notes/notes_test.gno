package notes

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

func TestANoteNeedsPeopleWhoDisagreeElsewhere(cur realm, t *testing.T) {
	registered := hasName
	defer func() { hasName = registered }()
	hasName = func(a address) bool { return a != testutils.TestAddress("nameless") }

	deposit, held := chain.Coins{{"ugnot", Deposit}}, chain.PackageAddress("gno.land/r/nym-kiniapp001/notes/v0")
	for _, name := range []string{"author", "writer", "a1", "a2", "a3", "b1"} {
		testing.SetRealm(testing.NewUserRealm(testutils.TestAddress(name)))
		uassert.AbortsWithMessage(t, cur, "send a deposit of 500000 ugnot", func() { join(cross(cur), nil) })
		join(cross(cur), deposit)
		testing.IssueCoins(held, deposit)
		uassert.AbortsWithMessage(t, cur, "you joined already", func() { join(cross(cur), deposit) })
	}

	testing.SetRealm(testing.NewUserRealm(testutils.TestAddress("author")))
	article := kini.Publish(cross(cur), "Title", "Some text.")
	first := Write(cross(cur), article, "A note that divides readers")
	uassert.AbortsWithMessage(t, cur, "you cannot rate your own note", func() { Rate(cross(cur), first, true) })
	uassert.AbortsWithMessage(t, cur, "you already wrote a note on this article", func() { Write(cross(cur), article, "Again") })
	uassert.AbortsWithMessage(t, cur, "no such article", func() { Write(cross(cur), 9999, "x") })
	uassert.AbortsWithMessage(t, cur, "a note must be one line of 1 to 280 bytes", func() { Write(cross(cur), article, "a\nb") })

	testing.SetRealm(testing.NewUserRealm(testutils.TestAddress("writer")))
	second := Write(cross(cur), article, "A note with *context*")

	testing.SetRealm(testing.NewUserRealm(testutils.TestAddress("nameless")))
	uassert.AbortsWithMessage(t, cur, "call Join with a deposit first", func() { Rate(cross(cur), first, true) })
	uassert.AbortsWithMessage(t, cur, "call Join with a deposit first", func() { Write(cross(cur), article, "x") })
	uassert.AbortsWithMessage(t, cur, "register a name at gno.land/r/sys/namereg/v0 before you join", func() { join(cross(cur), deposit) })
	uassert.False(t, registered(testutils.TestAddress("nameless")))

	// Three friends who agree on everything are not enough.
	for _, name := range []string{"a1", "a2", "a3"} {
		testing.SetRealm(testing.NewUserRealm(testutils.TestAddress(name)))
		Rate(cross(cur), first, true)
		Rate(cross(cur), second, true)
	}
	uassert.False(t, Shown(first))
	uassert.False(t, Shown(second))
	uassert.AbortsWithMessage(t, cur, "you already rated this note", func() { Rate(cross(cur), second, false) })

	// b1 disagrees with them about the first note, yet finds the second useful.
	testing.SetRealm(testing.NewUserRealm(testutils.TestAddress("b1")))
	Rate(cross(cur), first, false)
	Rate(cross(cur), second, true)
	uassert.False(t, Shown(first))
	uassert.True(t, Shown(second))

	// b1 has the deposit back after 30 days, once, and cannot rate any more.
	b1, read := testutils.TestAddress("b1"), banker.NewReadonlyBanker()
	uassert.AbortsWithMessage(t, cur, "wait until 30 days after your last note or rating", func() { Leave(cross(cur)) })
	testing.SkipHeights(int64(wait/time.Second)/5 + 1)
	before := read.GetCoins(b1).AmountOf("ugnot")
	Leave(cross(cur))
	uassert.Equal(t, before+Deposit, read.GetCoins(b1).AmountOf("ugnot"))
	uassert.Equal(t, int64(raters.Size())*Deposit, read.GetCoins(held).AmountOf("ugnot"))
	uassert.AbortsWithMessage(t, cur, "you have no deposit here", func() { Leave(cross(cur)) })

	page := Render(itoa(article))
	if !strings.Contains(page, "## Shown") || strings.Contains(page, "*context*") {
		t.Errorf("bad page:\n%s", page)
	}
	for _, p := range []string{"", "x", "0", "9999"} {
		if Render(p) == "" {
			t.Errorf("empty page for %q", p)
		}
	}
}
