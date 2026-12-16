package govern

import (
	"testing"

	"gno.land/p/nt/testutils/v0"
	"gno.land/p/nt/uassert/v0"
	"gno.land/r/gov/dao"
	"gno.land/r/nym-kiniapp001/kini/v0"
)

// A vote takes days. With Require as its first line, a proposal does nothing if
// the reason for it is gone by the time it runs.
func TestAProposalCanDependOnItsReason(cur realm, t *testing.T) {
	testing.SetRealm(testing.NewCodeRealm("gno.land/r/test/reason"))
	kini.Record(cross(cur), "load", "90")
	article := kini.Publish(cross(cur), "Why raise the limit", "Some text.")
	claim := kini.AddClaim(cross(cur), article, "Load is above 80", "gno.land/r/test/reason:load", "at-least", "80", 0)

	ran := 0
	proposal := func(cur realm) error {
		kini.Require(article, claim)
		ran++
		return nil
	}
	testing.SetRealm(testing.NewCodeRealm("gno.land/r/test/reason"))
	executor := dao.NewSimpleExecutor(0, cur, proposal, "raise the limit")
	testing.SetRealm(testing.NewCodeRealm("gno.land/r/gov/dao"))
	uassert.NoError(t, executor.Execute(cross(cur)))
	uassert.Equal(t, 1, ran)

	testing.SetRealm(testing.NewCodeRealm("gno.land/r/test/reason"))
	kini.Record(cross(cur), "load", "40")
	testing.SetRealm(testing.NewCodeRealm("gno.land/r/gov/dao"))
	if revive(func() { executor.Execute(cross(cur)) }) == nil {
		t.Error("the proposal ran without its reason")
	}
	uassert.Equal(t, 1, ran)
}

func TestReportsWhatTheCodeSays(cur realm, t *testing.T) {
	testing.SetRealm(testing.NewUserRealm(testutils.TestAddress("alice")))
	Refresh(cross(cur))
	for _, in := range [][2]string{{"t1-votes", "3"}, {"t2-votes", "2"}, {"t3-votes", "1"}, {"t1-target", "70"}} {
		value, _, _ := kini.Fact("gno.land/r/nym-kiniapp001/govern/v0:" + in[0])
		uassert.Equal(t, in[1], value, in[0])
	}
	uassert.AbortsWithMessage(t, cur, "no such fact: nope", func() { Report(cross(cur), "nope") })
	if Render("") == "" {
		t.Error("empty page")
	}
}

func TestCountsProposalsFromZero(t *testing.T) {
	made := int64(0)
	exists := func(id int64) bool { return id < made }
	uassert.Equal(t, int64(0), countFrom(0, exists))
	made = maxScan + 5
	uassert.Equal(t, int64(maxScan), countFrom(0, exists)) // the rest comes with the next call
	uassert.Equal(t, made, countFrom(maxScan, exists))
}
