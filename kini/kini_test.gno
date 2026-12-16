package kini

import (
	"strings"
	"testing"

	"gno.land/p/nt/testutils/v0"
	"gno.land/p/nt/uassert/v0"
	"gno.land/p/nt/urequire/v0"
)

const shop = "gno.land/r/test/shop"

// SetRealm only lasts for the function that calls it, so each test calls it directly.
var (
	alice = testutils.TestAddress("alice")
	bob   = testutils.TestAddress("bob")
)

func has(t *testing.T, text, want string) {
	t.Helper()
	if !strings.Contains(text, want) {
		t.Errorf("missing %q in:\n%s", want, text)
	}
}

func hasNot(t *testing.T, text, bad string) {
	t.Helper()
	if strings.Contains(text, bad) {
		t.Errorf("unexpected %q in:\n%s", bad, text)
	}
}


func TestClaimFollowsTheFact(cur realm, t *testing.T) {
	testing.SetRealm(testing.NewUserRealm(alice))
	id := Publish(cross(cur), "Menu", "Some text.")
	n := AddClaim(cross(cur), id, "Coffee costs 25000", shop+":price", "is", "25000", 0)
	uassert.Equal(t, "NO DATA", Status(id, n))

	testing.SetRealm(testing.NewCodeRealm(shop))
	uassert.True(t, Record(cross(cur), "price", "25000"))
	uassert.Equal(t, "TRUE", Status(id, n))
	uassert.True(t, Record(cross(cur), "price", "30000"))
	uassert.Equal(t, "NO LONGER TRUE", Status(id, n))

	page := Render("a/" + itoa(id))
	has(t, page, "[!CAUTION] NO LONGER TRUE: Coffee costs 25000")
	has(t, page, "Now **30000**")
	has(t, Render(""), "went from **25000** to **30000**")

	uassert.True(t, Record(cross(cur), "price", "25000"))
	uassert.Equal(t, "TRUE", Status(id, n))
}

func TestClaimGoesStale(cur realm, t *testing.T) {
	testing.SetRealm(testing.NewUserRealm(alice))
	id := Publish(cross(cur), "Fresh", "Some text.")
	n := AddClaim(cross(cur), id, "Open", shop+":open", "is", "yes", 10)
	testing.SetRealm(testing.NewCodeRealm(shop))
	Record(cross(cur), "open", "yes")
	testing.SkipHeights(10)
	uassert.Equal(t, "TRUE", Status(id, n))
	testing.SkipHeights(1)
	uassert.Equal(t, "STALE", Status(id, n))
	has(t, Render("a/"+itoa(id)), "[!WARNING] STALE")

	Record(cross(cur), "open", "yes") // same value, new report
	uassert.Equal(t, "TRUE", Status(id, n))
}

func TestOnlyRealmsRecordAndOnlyForThemselves(cur realm, t *testing.T) {
	before := facts.Size()
	testing.SetRealm(testing.NewUserRealm(alice))
	uassert.False(t, Record(cross(cur), "price", "1"))
	uassert.Equal(t, before, facts.Size())

	testing.SetRealm(testing.NewCodeRealm("gno.land/r/test/honest"))
	Record(cross(cur), "x", "1")
	testing.SetRealm(testing.NewCodeRealm("gno.land/r/test/liar"))
	Record(cross(cur), "x", "2")
	v, _, ok := Fact("gno.land/r/test/honest:x")
	uassert.True(t, ok)
	uassert.Equal(t, "1", v)
}

func TestRecordRefusesBadInput(cur realm, t *testing.T) {
	testing.SetRealm(testing.NewCodeRealm("gno.land/r/test/bad"))
	before := facts.Size()
	for _, in := range [][2]string{
		{"", "1"}, {"Price", "1"}, {"a b", "1"}, {"a:b", "1"}, {"a/b", "1"},
		{strings.Repeat("a", maxName+1), "1"},
		{"ok", ""}, {"ok", "  "}, {"ok", "two\nlines"}, {"ok", strings.Repeat("1", maxValue+1)},
	} {
		uassert.False(t, Record(cross(cur), in[0], in[1]), in[0]+" / "+in[1])
	}
	uassert.Equal(t, before, facts.Size())
}

func TestHistoryIsBounded(cur realm, t *testing.T) {
	testing.SetRealm(testing.NewCodeRealm("gno.land/r/test/busy"))
	for i := 0; i < maxHistory+5; i++ {
		Record(cross(cur), "n", itoa(i))
	}
	f := facts.Get("gno.land/r/test/busy:n").(*fact)
	uassert.Equal(t, maxHistory, len(f.history))
	uassert.Equal(t, itoa(maxHistory+4), f.value())
	uassert.Equal(t, itoa(maxHistory+3), f.previous())
}

func TestOnlyTheAuthorChangesAnArticle(cur realm, t *testing.T) {
	testing.SetRealm(testing.NewUserRealm(alice))
	id := Publish(cross(cur), "Mine", "Some text.")
	n := AddClaim(cross(cur), id, "c", shop+":price", "is", "1", 0)
	testing.SetRealm(testing.NewUserRealm(bob))
	const denied = "only the author can change this article"
	uassert.AbortsWithMessage(t, cur, denied, func() { Edit(cross(cur), id, "Hijack", "x") })
	uassert.AbortsWithMessage(t, cur, denied, func() { AddClaim(cross(cur), id, "c", shop+":price", "is", "1", 0) })
	uassert.AbortsWithMessage(t, cur, denied, func() { RemoveClaim(cross(cur), id, n) })
	has(t, Render("a/"+itoa(id)), "# Mine")
}

func TestEditAndRemove(cur realm, t *testing.T) {
	testing.SetRealm(testing.NewUserRealm(alice))
	id := Publish(cross(cur), "Draft", "Some text.")
	first := AddClaim(cross(cur), id, "first", shop+":edit", "is", "1", 0)
	second := AddClaim(cross(cur), id, "second", shop+":edit", "is", "2", 0)
	Edit(cross(cur), id, "Final", "New text.")
	RemoveClaim(cross(cur), id, first)
	a := getArticle(id)
	uassert.Equal(t, 5, a.revision)
	uassert.Equal(t, "", Status(id, first))
	uassert.Equal(t, "NO DATA", Status(id, second)) // numbers do not shift
	f := facts.Get(shop + ":edit").(*fact)
	uassert.Equal(t, 1, len(f.citedBy))
	has(t, Render("f/"+itoa(f.id)), "[Final]")
	RemoveClaim(cross(cur), id, second)
	uassert.Equal(t, 0, len(f.citedBy))
	hasNot(t, Render("f/"+itoa(f.id)), "[Final]")
	_, _, ok := Fact(shop + ":edit")
	uassert.False(t, ok, "cited is not reported")
	uassert.AbortsWithMessage(t, cur, "no such claim", func() { RemoveClaim(cross(cur), id, second) })
}

func TestAddClaimRefusesBadInput(cur realm, t *testing.T) {
	testing.SetRealm(testing.NewUserRealm(alice))
	id := Publish(cross(cur), "Checks", "Some text.")
	add := func(text, fact, op, want string, age int64) func() {
		return func() { AddClaim(cross(cur), id, text, fact, op, want, age) }
	}
	uassert.AbortsWithMessage(t, cur, `fact must look like "gno.land/r/name/realm:fact-name"`, add("t", "price", "is", "1", 0))
	uassert.AbortsWithMessage(t, cur, `op must be "is", "is-not", "at-least" or "at-most"`, add("t", shop+":p", ">", "1", 0))
	uassert.AbortsWithMessage(t, cur, "at-least and at-most need a number", add("t", shop+":p", "at-least", "many", 0))
	uassert.AbortsWithMessage(t, cur, "maxAge cannot be negative", add("t", shop+":p", "is", "1", -1))
	for i := 0; i < maxClaims; i++ {
		add("t", shop+":p", "is", "1", 0)()
	}
	uassert.AbortsWithMessage(t, cur, "an article can hold at most 20 claims", add("t", shop+":p", "is", "1", 0))
}

func TestHostileTextStaysText(cur realm, t *testing.T) {
	testing.SetRealm(testing.NewUserRealm(alice))
	id := Publish(cross(cur), "# [x](javascript:1) <gno-button />", "# Fake heading\n\n<gno-form exec=\"Edit\">\n</gno-form>")
	AddClaim(cross(cur), id, "> [!SUCCESS] TRUE: fake **bold**", shop+":hostile", "is", "</gno-form>", 0)
	page := Render("a/" + itoa(id))
	hasNot(t, page, "\n# Fake heading")
	hasNot(t, page, "\n<gno-form")
	hasNot(t, page, "**bold**")
	has(t, page, "[!NOTE] NO DATA")
	hasNot(t, Render("a/"+itoa(id)+"/edit"), `value="<`)
}

func TestJSON(cur realm, t *testing.T) {
	uassert.Equal(t, `"a\"b\\c\nd\u0001"`, quote("a\"b\\c\nd\x01"))
	testing.SetRealm(testing.NewUserRealm(alice))
	id := Publish(cross(cur), `Say "hi"`, "Some text.")
	AddClaim(cross(cur), id, "c", "gno.land/r/test/json:v", "is", "1", 0)
	testing.SetRealm(testing.NewCodeRealm("gno.land/r/test/json"))
	Record(cross(cur), "v", "1")
	got := Render("json/" + itoa(id))
	has(t, got, `"title":"Say \"hi\""`)
	has(t, got, `"status":"TRUE"`)
	has(t, got, `"now":"1"`)
	has(t, Render("json"), `"articles":[{`)
	uassert.Equal(t, "null", Render("json/999999"))
}

func TestConclusionFollowsItsPremises(cur realm, t *testing.T) {
	testing.SetRealm(testing.NewUserRealm(alice))
	base := Publish(cross(cur), "Prices", "Some text.")
	cheap := AddClaim(cross(cur), base, "Coffee is cheap", shop+":c1", "at-most", "100", 0)
	open := AddClaim(cross(cur), base, "The shop is open", shop+":c2", "is", "yes", 10)

	testing.SetRealm(testing.NewUserRealm(bob)) // anyone can build on anyone's claims
	id := Publish(cross(cur), "Advice", "Some text.")
	meet := AddConclusion(cross(cur), id, "Meet at the shop", itoa(base)+"."+itoa(cheap)+", "+itoa(base)+"."+itoa(open))
	tell := AddConclusion(cross(cur), id, "Tell the others", itoa(id)+"."+itoa(meet))
	uassert.Equal(t, "NO DATA", Status(id, meet))

	testing.SetRealm(testing.NewCodeRealm(shop))
	Record(cross(cur), "c1", "50")
	Record(cross(cur), "c2", "yes")
	uassert.Equal(t, "TRUE", Status(id, meet))
	uassert.Equal(t, "TRUE", Status(id, tell))

	testing.SkipHeights(11)
	uassert.Equal(t, "STALE", Status(id, meet))
	uassert.Equal(t, "STALE", Status(id, tell))

	Record(cross(cur), "c1", "500") // a broken premise outweighs a stale one
	uassert.Equal(t, "UNSUPPORTED", Status(id, meet))
	uassert.Equal(t, "UNSUPPORTED", Status(id, tell))
	page := Render("a/" + itoa(id))
	has(t, page, "[!CAUTION] UNSUPPORTED: Meet at the shop")
	has(t, page, "NO LONGER TRUE: [Coffee is cheap]")
	has(t, page, "**2 unsupported**")
	got := Render("json/" + itoa(id))
	has(t, got, `"status":"UNSUPPORTED"`)
	has(t, got, `"restsOn":[{"article":`+itoa(base)+`,"n":`+itoa(cheap)+`,"text":"Coffee is cheap","status":"NO LONGER TRUE"}`)
}

func TestRemovedPremiseNoLongerSupports(cur realm, t *testing.T) {
	testing.SetRealm(testing.NewCodeRealm(shop))
	Record(cross(cur), "r1", "1")
	testing.SetRealm(testing.NewUserRealm(alice))
	id := Publish(cross(cur), "Gone", "Some text.")
	n := AddClaim(cross(cur), id, "one", shop+":r1", "is", "1", 0)
	c := AddConclusion(cross(cur), id, "so", itoa(id)+"."+itoa(n))
	uassert.Equal(t, "TRUE", Status(id, c))
	RemoveClaim(cross(cur), id, n)
	uassert.Equal(t, "UNSUPPORTED", Status(id, c))
	has(t, Render("a/"+itoa(id)), "removed by its author")
	RemoveClaim(cross(cur), id, c) // a conclusion has no fact to uncite
	uassert.Equal(t, "", Status(id, c))
}

func TestAddConclusionRefusesBadInput(cur realm, t *testing.T) {
	testing.SetRealm(testing.NewUserRealm(alice))
	id := Publish(cross(cur), "Bad", "Some text.")
	n := AddClaim(cross(cur), id, "one", shop+":b1", "is", "1", 0)
	ref := itoa(id) + "." + itoa(n)
	add := func(restsOn string) func() {
		return func() { AddConclusion(cross(cur), id, "so", restsOn) }
	}
	const shape = `restsOn must list claims as article.claim, like "1.2, 3.1"`
	for _, bad := range []string{"", "1", "x.y", ref + ",", "1.2.3"} {
		uassert.AbortsWithMessage(t, cur, shape, add(bad))
	}
	uassert.AbortsWithMessage(t, cur, "no such claim: "+itoa(id)+".2", add(itoa(id)+".2")) // itself
	uassert.AbortsWithMessage(t, cur, "a claim is listed twice: "+ref, add(ref+","+ref))
	testing.SetRealm(testing.NewUserRealm(bob))
	uassert.AbortsWithMessage(t, cur, "only the author can change this article", add(ref))
}

// Without a limit, conclusions on conclusions would double the work per level.
func TestConclusionWorkIsBounded(cur realm, t *testing.T) {
	testing.SetRealm(testing.NewUserRealm(alice))
	id := Publish(cross(cur), "Deep", "Some text.")
	prev := AddClaim(cross(cur), id, "base", shop+":deep", "is", "1", 0)
	for i := 1; i < maxWeight; i++ {
		prev = AddConclusion(cross(cur), id, "next", itoa(id)+"."+itoa(prev))
	}
	uassert.AbortsWithMessage(t, cur, "a conclusion can rest on at most 10 claims, counting what those rest on",
		func() { AddConclusion(cross(cur), id, "too deep", itoa(id)+"."+itoa(prev)) })
}

func TestPublishWithClaim(cur realm, t *testing.T) {
	testing.SetRealm(testing.NewUserRealm(alice))
	id := PublishWithClaim(cross(cur), "One step", "Some text.", "c", shop+":once", "is", "1", 0)
	uassert.Equal(t, "NO DATA", Status(id, 1))
	uassert.Equal(t, alice, getArticle(id).author)
	has(t, Render("new"), `exec="PublishWithClaim"`)
}

func TestPagesDoNotPanic(cur realm, t *testing.T) {
	urequire.NotPanics(t, cur, func() {
		for _, p := range []string{"", "?page=99", "?page=-1", "a/0", "a/x", "a/999", "a/1/edit", "f", "f/0", "f/1", "new", "docs", "nope", "a/"} {
			if Render(p) == "" {
				t.Errorf("empty page for %q", p)
			}
		}
	})
}
