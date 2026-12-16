// Package vault shows a realm that only works while its own terms are true. It
// publishes the terms as a Kini article and checks them with one line. This is an
// example without real money: it counts points.
package vault

import (
	"strconv"

	"gno.land/r/nym-kiniapp001/kini/v0"
)

var (
	held, owed   = 100, 80 // points
	terms, rule1 int
)

func init(cur realm) {
	report(cur)
	self := "gno.land/r/nym-kiniapp001/vault/v0:"
	terms = kini.Publish(cross(cur), "Terms of the vault", "We lend only while we hold more than we owe. [claim 1]")
	rule1 = kini.AddClaim(cross(cur), terms, "The vault holds at least what it owes", self+"held", "at-least", self+"owed", 0)
}

// Lend hands out points, but not once the terms are broken.
func Lend(cur realm, n int) {
	kini.Require(terms, rule1) // the one line
	if n < 1 || n > held {
		panic("not that many")
	}
	held -= n
	report(cur)
}

// Repay brings points back.
func Repay(cur realm, n int) {
	if n < 1 || n > 1000 {
		panic("repay 1 to 1000")
	}
	held += n
	report(cur)
}

func report(cur realm) {
	kini.Record(cross(cur), "held", strconv.Itoa(held))
	kini.Record(cross(cur), "owed", strconv.Itoa(owed))
}

// Render links to the terms.
func Render(_ string) string {
	return "# Vault\n\nHolds " + strconv.Itoa(held) + ", owes " + strconv.Itoa(owed) + ". [The terms](/r/nym-kiniapp001/kini/v0:a/" + strconv.Itoa(terms) + ") are **" + kini.Status(terms, rule1) + "**.\n"
}
