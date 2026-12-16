package vault

import (
	"testing"

	"gno.land/p/nt/testutils/v0"
	"gno.land/p/nt/uassert/v0"
	"gno.land/r/nym-kiniapp001/kini/v0"
)

func TestStopsWhenTheTermsBreak(cur realm, t *testing.T) {
	testing.SetRealm(testing.NewUserRealm(testutils.TestAddress("alice")))
	Lend(cross(cur), 30) // 70 left, 80 owed
	uassert.AbortsWithMessage(t, cur, "claim "+ref()+" does not hold: NO LONGER TRUE", func() { Lend(cross(cur), 1) })
	Repay(cross(cur), 30)
	Lend(cross(cur), 1)
}

func ref() string {
	if kini.Title(terms) != "Terms of the vault" {
		panic("wrong article")
	}
	return itoa(terms) + "." + itoa(rule1)
}

func itoa(n int) string {
	if n < 10 {
		return string(rune('0' + n))
	}
	return itoa(n/10) + string(rune('0'+n%10))
}
