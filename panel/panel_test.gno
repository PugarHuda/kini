package panel

import (
	"strings"
	"testing"

	"gno.land/p/nt/testutils/v0"
	"gno.land/p/nt/uassert/v0"
	"gno.land/r/nym-kiniapp001/kini/v0"
)

var (
	a = testutils.TestAddress("a")
	b = testutils.TestAddress("b")
	c = testutils.TestAddress("c")
)

func fact(id int) string {
	v, _, _ := kini.Fact("gno.land/r/nym-kiniapp001/panel/v0:p-" + itoa(id))
	return v
}

// factID finds the number of a fact in the JSON list of facts.
func factID(list, key string) string {
	before, _, _ := strings.Cut(list, key)
	_, id, _ := strings.Cut(before[strings.LastIndex(before, "{"):], `"id":`)
	id, _, _ = strings.Cut(id, ",")
	return id
}

func TestOneLiarCannotMoveTheMedian(cur realm, t *testing.T) {
	testing.SetRealm(testing.NewUserRealm(a))
	id := Create(cross(cur), "Rupiah per dollar", a.String()+", "+b.String()+","+c.String(), 2, 1)
	uassert.Equal(t, "", Report(cross(cur), id, "16500"))
	uassert.Equal(t, "", Report(cross(cur), id, "16510")) // the same member again is still one report
	uassert.Equal(t, "", fact(id))
	testing.SetRealm(testing.NewUserRealm(b))
	uassert.Equal(t, "16490.5", Report(cross(cur), id, "16490.5"))
	testing.SetRealm(testing.NewUserRealm(c))
	uassert.Equal(t, "16510", Report(cross(cur), id, "999999999"))
	uassert.Equal(t, "16510", fact(id))
	if page := kini.Render("json/f"); !strings.Contains(kini.Render("json/f/"+factID(page, "panel/v0:p-"+itoa(id))), "median of 3 reports from 16490.5 to 999999999") {
		t.Error("the note does not say how far apart the reports are")
	}
	if !strings.Contains(Render(""), "**16510**, needs 2 of 3") {
		t.Error(Render(""))
	}

	testing.SkipHeights(721) // just over an hour: the others are too old now
	uassert.Equal(t, "", Report(cross(cur), id, "5"))
	uassert.Equal(t, "16510", fact(id))

	uassert.AbortsWithMessage(t, cur, "the value must be a plain number", func() { Report(cross(cur), id, "lots") })
	testing.SetRealm(testing.NewUserRealm(testutils.TestAddress("stranger")))
	uassert.AbortsWithMessage(t, cur, "only a member can report", func() { Report(cross(cur), id, "1") })
	uassert.AbortsWithMessage(t, cur, "no such panel", func() { Report(cross(cur), 9999, "1") })
}

func TestCreateRefusesWeakPanels(cur realm, t *testing.T) {
	testing.SetRealm(testing.NewUserRealm(a))
	three := a.String() + "," + b.String() + "," + c.String()
	for _, in := range []struct {
		name, members string
		quorum, hours int
		want          string
	}{
		{"", three, 2, 1, "the name must be one line of 1 to 120 bytes"},
		{"n", a.String() + "," + b.String(), 2, 1, "a panel has 3 to 15 members"},
		{"n", three + "," + a.String(), 3, 1, "a member is listed twice: " + a.String()},
		{"n", three + ",x", 3, 1, "not an address: x"},
		{"n", three, 1, 1, "the quorum must be more than half of the members"},
		{"n", three, 4, 1, "the quorum must be more than half of the members"},
		{"n", three, 2, 0, "reports can stay good for 1 to 720 hours"},
	} {
		uassert.AbortsWithMessage(t, cur, in.want, func() { Create(cross(cur), in.name, in.members, in.quorum, in.hours) })
	}
}
