package lamp

import (
	"testing"

	"gno.land/p/nt/testutils/v0"
	"gno.land/p/nt/uassert/v0"
	"gno.land/r/g1zjumaghw5cgzhyj46eygvd452p6the6n56dppx/lamplighter/registry/v2"
	"gno.land/r/nym-kiniapp001/kini/v0"
)

func TestOnlyTheRegistryRunsTheJob(cur realm, t *testing.T) {
	uassert.True(t, registry.Exists(jobs[0]))
	uassert.True(t, registry.Exists(jobs[1]))
	uassert.Equal(t, "gno.land/r/nym-kiniapp001/lamp/v0", registry.Owner(jobs[0]))

	testing.SetRealm(testing.NewUserRealm(testutils.TestAddress("alice")))
	if err := refreshSources(cross(cur), jobs[0]); err == nil {
		t.Error("a wallet ran the job")
	}
	testing.SetRealm(testing.NewCodeRealm(registry.Path()))
	if err := refreshSources(cross(cur), jobs[1]); err == nil {
		t.Error("the wrong job ran")
	}
	_, _, ok := kini.Fact("gno.land/r/nym-kiniapp001/sources/v0:validators")
	uassert.False(t, ok)
	if err := refreshSources(cross(cur), jobs[0]); err != nil {
		t.Error(err)
	}
	_, _, ok = kini.Fact("gno.land/r/nym-kiniapp001/sources/v0:validators")
	uassert.True(t, ok)
}
