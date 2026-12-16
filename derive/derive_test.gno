package derive

import (
	"strconv"
	"strings"
	"testing"

	"gno.land/p/nt/testutils/v0"
	"gno.land/p/nt/uassert/v0"
	"gno.land/r/nym-kiniapp001/kini/v0"
)

const bank = "gno.land/r/test/bank"

func TestWorksOutANewFact(cur realm, t *testing.T) {
	testing.SetRealm(testing.NewCodeRealm(bank))
	kini.Record(cross(cur), "reserves", "150.5")
	kini.Record(cross(cur), "supply", "200")
	kini.Record(cross(cur), "zero", "0")
	kini.Record(cross(cur), "word", "many")
	a, b := bank+":reserves", bank+":supply"

	testing.SetRealm(testing.NewUserRealm(testutils.TestAddress("alice")))
	for op, want := range map[string]string{"percent-of": "75.25", "per": "0.7525", "plus": "350.5", "minus": "-49.5"} {
		id := Define(cross(cur), "Backing", a, op, b, 100)
		uassert.Equal(t, want, Report(cross(cur), id), op)
		got, _, _ := kini.Fact("gno.land/r/nym-kiniapp001/derive/v0:d-" + strconv.Itoa(id))
		uassert.Equal(t, want, got, op)
	}
	uassert.True(t, strings.Contains(Render(""), "Backing"))

	for _, in := range []struct{ a, op, b, want string }{
		{a, "times", b, `op must be "percent-of", "per", "plus" or "minus"`},
		{a, "per", bank + ":none", "nothing was reported for " + bank + ":none"},
		{a, "per", bank + ":word", bank + ":word is not a number between -10^12 and 10^12"},
		{a, "per", bank + ":zero", "cannot divide by zero"},
		{"gno.land/r/nym-kiniapp001/derive/v0:d-1", "per", b, "a fact made here cannot be an input, because its age would be lost"},
	} {
		uassert.AbortsWithMessage(t, cur, in.want, func() { Define(cross(cur), "x", in.a, in.op, in.b, 100) })
	}
	uassert.AbortsWithMessage(t, cur, "the name must be one line of 1 to 120 bytes", func() { Define(cross(cur), "x\x01", a, "per", b, 100) })
	uassert.AbortsWithMessage(t, cur, "maxAge must be at least 1 block", func() { Define(cross(cur), "x", a, "per", b, 0) })
	uassert.AbortsWithMessage(t, cur, "no such rule", func() { Report(cross(cur), 99) })

	// Old inputs cannot come back looking fresh.
	testing.SkipHeights(101)
	uassert.AbortsWithMessage(t, cur, a+" is older than 100 blocks, report it first", func() { Report(cross(cur), 1) })
}

func TestNumbers(t *testing.T) {
	for in, want := range map[string]string{"0": "0", "-0.5": "-0.5", "12.3456789": "12.345678", "1000000000000": "1000000000000", "7.10": "7.1"} {
		n, ok := parse(in)
		uassert.True(t, ok, in)
		uassert.Equal(t, want, format(n, digits))
	}
	for _, in := range []string{"", "x", "1e3", "1000000000001", "99999999999999999999"} {
		_, ok := parse(in)
		uassert.False(t, ok, in)
	}
	big, _ := parse("1000000000000")
	small, _ := parse("0.000001")
	uassert.Equal(t, "1000000000000", format(divide(big, 10000, 1000000), places))
	defer func() { uassert.Equal(t, "the result is too large", recover().(string)) }()
	divide(big, 1000000, small)
	t.Error("an overflow went through")
}
