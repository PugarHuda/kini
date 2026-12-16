// Package tipjar shows the smallest way to use Kini: report a number whenever it
// changes. Copy the line with kini.Record into your own realm.
package tipjar

import (
	"strconv"

	"gno.land/r/nym-kiniapp001/kini/v0"
)

var tips int

// Tip counts a tip. Articles about this jar change in the same transaction.
func Tip(cur realm) {
	tips++
	kini.Record(cross(cur), "tips", strconv.Itoa(tips)) // the one line
}

// Render shows the count.
func Render(_ string) string { return "# Tip jar\n\n" + strconv.Itoa(tips) + " tips so far.\n" }
