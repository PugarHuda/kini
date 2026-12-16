package lamp

import (
	"chain/runtime"
	"strings"
	"testing"
	"time"

	"gno.land/p/nt/testutils/v0"
	"gno.land/p/nt/uassert/v0"
	"gno.land/r/g1zjumaghw5cgzhyj46eygvd452p6the6n56dppx/lamplighter/registry/v2"
	"gno.land/r/nym-kiniapp001/kini/v0"
)

func TestOnlyTheRegistryRunsTheJob(cur realm, t *testing.T) {
	uassert.True(t, registry.Exists(job))
	uassert.Equal(t, "gno.land/r/nym-kiniapp001/lamp/v0", registry.Owner(job))

	testing.SetRealm(testing.NewUserRealm(testutils.TestAddress("alice")))
	if err := refresh(cross(cur), job); err == nil {
		t.Error("a wallet ran the job")
	}
	testing.SetRealm(testing.NewCodeRealm(registry.Path()))
	if err := refresh(cross(cur), job+1); err == nil {
		t.Error("the wrong job ran")
	}
}

func TestEveryTurnReports(cur realm, t *testing.T) {
	testing.SetRealm(testing.NewCodeRealm(registry.Path()))
	for range turns {
		now := turn(time.Now().Unix())
		if err := refresh(cross(cur), job); err != nil {
			t.Error(now, err)
		}
		_, height, _ := kini.Fact("gno.land/r/nym-kiniapp001/sources/v0:" + now)
		uassert.Equal(t, runtime.ChainHeight(), height, now)
		testing.SkipHeights(every / 5) // 5 seconds each
	}
}

// Only the owner can stop the job and take back what is left, start it again, and
// hand it over.
func TestOnlyTheDeployerStopsTheJob(cur realm, t *testing.T) {
	testing.SetRealm(testing.NewUserRealm(testutils.TestAddress("alice")))
	uassert.AbortsWithMessage(t, cur, "only the owner of the lamp can do this", func() { Stop(cross(cur)) })
	testing.SetRealm(testing.NewUserRealm(owner))
	Stop(cross(cur))
	uassert.False(t, registry.Exists(job))
	uassert.True(t, strings.Contains(Render(""), "stopped"))
	Start(cross(cur))
	uassert.True(t, registry.Exists(job))
	uassert.AbortsWithMessage(t, cur, "the job is running already", func() { Start(cross(cur)) })
	uassert.True(t, strings.Contains(Render("json"), `"running":true,"balance":0,"reward":40000,"every":43200,`))

	bob := testutils.TestAddress("bob")
	OfferOwnership(cross(cur), bob)
	uassert.AbortsWithMessage(t, cur, "the lamp was not offered to you", func() { AcceptOwnership(cross(cur)) })
	testing.SetRealm(testing.NewUserRealm(bob))
	AcceptOwnership(cross(cur))
	Stop(cross(cur))
}
