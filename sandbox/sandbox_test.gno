package sandbox

import (
	"testing"

	"gno.land/p/nt/testutils/v0"
	"gno.land/p/nt/uassert/v0"
	"gno.land/r/nym-kiniapp001/kini/v0"
)

const key = "gno.land/r/nym-kiniapp001/sandbox/v0:"

// Anyone can break the article, anyone can fix it, and every turn is counted.
func TestAnyoneCanBreakAndFixIt(cur realm, t *testing.T) {
	testing.SetRealm(testing.NewUserRealm(testutils.TestAddress("alice")))
	id := kini.Publish(cross(cur), "Small numbers", "It stays small.")
	small := kini.AddClaim(cross(cur), id, "The number is 10 or less", key+"number", "at-most", "10", 0)
	used := kini.AddClaim(cross(cur), id, "Readers have changed it at least twice", key+"uses", "at-least", "2", 0)

	testing.SetRealm(testing.NewUserRealm(testutils.TestAddress("bob")))
	Set(cross(cur), 11)
	uassert.Equal(t, "NO LONGER TRUE", kini.Status(id, small))
	uassert.Equal(t, "NO LONGER TRUE", kini.Status(id, used))

	Set(cross(cur), 7)
	uassert.Equal(t, "TRUE", kini.Status(id, small))
	uassert.Equal(t, "TRUE", kini.Status(id, used))

	uassert.AbortsWithMessage(t, cur, "the number must be between 0 and 1000", func() { Set(cross(cur), 1001) })
	uassert.AbortsWithMessage(t, cur, "the number must be between 0 and 1000", func() { Set(cross(cur), -1) })
	uassert.Equal(t, "TRUE", kini.Status(id, small))
}
