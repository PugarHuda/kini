package neighbours

import (
	"strings"
	"testing"

	"gno.land/p/nt/uassert/v0"
	"gno.land/r/nym-kiniapp001/kini/v0"
)

func TestFieldAndScale(t *testing.T) {
	json := `{"size":9,"escrow":"19000000","low":-5,"height":"1"}`
	for name, want := range map[string]string{"size": "9", "escrow": "19000000", "low": "-5", "none": ""} {
		uassert.Equal(t, want, field(json, name))
	}
	for _, c := range []struct {
		n, decimals int64
		want        string
	}{{19000000, 6, "19"}, {2500000, 6, "2.5"}, {1, 6, "0.000001"}, {0, 6, "0"}, {198, 0, "198"}, {-1250, 3, "-1.25"}} {
		uassert.Equal(t, c.want, scale(c.n, c.decimals))
	}
	_, _, err := gnot("x")
	uassert.NotEqual(t, "", err)
}

func TestReport(cur realm, t *testing.T) {
	Report(cross(cur), "guildhall-escrow")
	value, _, ok := kini.Fact("gno.land/r/nym-kiniapp001/neighbours/v0:guildhall-escrow")
	uassert.True(t, ok)
	uassert.Equal(t, "0", value)
	for _, e := range entries {
		value, _, err := read(e.name)
		uassert.True(t, (value == "") == (err != ""), e.name)
	}
	uassert.AbortsWithMessage(t, cur, "no such fact: x", func() { Report(cross(cur), "x") })
	uassert.AbortsWithMessage(t, cur, "Almanac has no reading yet", func() { Report(cross(cur), "rhine-kaub-cm") })
	uassert.True(t, strings.Contains(Render(""), "Almanac has no reading yet"))
}
