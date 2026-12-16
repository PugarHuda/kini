package notes

import (
	"strings"
	"testing"

	"gno.land/p/nt/testutils/v0"
	"gno.land/p/nt/uassert/v0"
	"gno.land/r/nym-kiniapp001/kini/v0"
)

func TestANoteNeedsPeopleWhoDisagreeElsewhere(cur realm, t *testing.T) {
	registered := hasName
	defer func() { hasName = registered }()
	hasName = func(a address) bool { return a != testutils.TestAddress("nameless") }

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
	uassert.AbortsWithMessage(t, cur, "register a name at gno.land/r/sys/namereg/v0 before you rate", func() { Rate(cross(cur), first, true) })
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
