package sources

import (
	"testing"

	"gno.land/p/nt/uassert/v0"
	"gno.land/r/nym-kiniapp001/kini/v0"
)

func TestRefreshReportsEverySource(cur realm, t *testing.T) {
	Refresh(cross(cur))
	for name, want := range map[string]string{
		"validators":       validatorCount(),
		"registered-names": nameCount(),
		"wrapped-gnot":     wrappedGnot(),
		"names-open":       "yes",
	} {
		got, _, ok := kini.Fact("gno.land/r/nym-kiniapp001/sources/v0:" + name)
		uassert.True(t, ok, name)
		uassert.Equal(t, want, got, name)
	}
}
