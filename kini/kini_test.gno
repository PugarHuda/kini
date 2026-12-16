package kini

import (
	"chain/runtime"
	"strings"
	"testing"
	"time"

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
	uassert.Equal(t, maxHistory, len(f.history()))
	uassert.Equal(t, itoa(5), f.history()[0].value) // the oldest went first
	uassert.Equal(t, itoa(maxHistory+4), f.value())
	uassert.Equal(t, itoa(maxHistory+3), f.previous())
}

func TestOnlyTheAuthorChangesAnArticle(cur realm, t *testing.T) {
	testing.SetRealm(testing.NewUserRealm(alice))
	id := Publish(cross(cur), "Mine", "Some text.")
	n := AddClaim(cross(cur), id, "c", shop+":price", "is", "1", 0)
	testing.SetRealm(testing.NewUserRealm(bob))
	const denied = "only the author and the editors can change this article"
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
	uassert.AbortsWithMessage(t, cur, `op must be "is", "is-not", "at-least", "at-most" or "within"`, add("t", shop+":p", ">", "1", 0))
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

// Removing a claim deep in a chain must not make anything TRUE. A conclusion is
// never proven false, so "that conclusion does not hold" is never proven either.
func TestRemovingAClaimMakesNothingTrue(cur realm, t *testing.T) {
	testing.SetRealm(testing.NewCodeRealm(shop))
	Record(cross(cur), "r2", "1")
	testing.SetRealm(testing.NewUserRealm(bob))
	base := Publish(cross(cur), "Base", "Some text.")
	n := AddClaim(cross(cur), base, "one", shop+":r2", "is", "1", 0)
	testing.SetRealm(testing.NewUserRealm(alice))
	id := Publish(cross(cur), "Above", "Some text.")
	so := AddConclusion(cross(cur), id, "so", itoa(base)+"."+itoa(n))
	not := AddConclusion(cross(cur), id, "so does not hold", "!"+itoa(id)+"."+itoa(so))
	uassert.Equal(t, "UNSUPPORTED", Status(id, not))

	testing.SetRealm(testing.NewUserRealm(bob))
	RemoveClaim(cross(cur), base, n)
	uassert.Equal(t, "UNSUPPORTED", Status(id, so))
	uassert.Equal(t, "UNSUPPORTED", Status(id, not))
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
	uassert.AbortsWithMessage(t, cur, "only the author and the editors can change this article", add(ref))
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
	uassert.Equal(t, "One step", Title(id))
	uassert.Equal(t, "", Title(99999))
	uassert.Equal(t, "NO DATA", Status(id, 1))
	uassert.Equal(t, alice, getArticle(id).author)
	has(t, Render("new"), `exec="PublishWithClaim"`)
}

func TestClaimComparesTwoFacts(cur realm, t *testing.T) {
	testing.SetRealm(testing.NewUserRealm(alice))
	id := Publish(cross(cur), "Backed", "Some text.")
	n := AddClaim(cross(cur), id, "Reserves cover the supply", shop+":reserve", "at-least", shop+":supply", 10)
	testing.SetRealm(testing.NewCodeRealm(shop))
	Record(cross(cur), "reserve", "100")
	uassert.Equal(t, "NO DATA", Status(id, n))
	Record(cross(cur), "supply", "90")
	uassert.Equal(t, "TRUE", Status(id, n))
	Record(cross(cur), "supply", "101")
	uassert.Equal(t, "NO LONGER TRUE", Status(id, n))
	has(t, Render("a/"+itoa(id)), "is at least [supply]")
	has(t, Render("json/"+itoa(id)), `"wantFact":"`+shop+`:supply","want":"101"`)

	testing.SkipHeights(11)
	Record(cross(cur), "reserve", "200") // the older of the two reports decides
	uassert.Equal(t, "STALE", Status(id, n))

	testing.SetRealm(testing.NewUserRealm(alice))
	supply := facts.Get(shop + ":supply").(*fact)
	uassert.Equal(t, 1, len(supply.citedBy))
	RemoveClaim(cross(cur), id, n)
	uassert.Equal(t, 0, len(supply.citedBy))
}

func TestNoteExplainsAChange(cur realm, t *testing.T) {
	testing.SetRealm(testing.NewCodeRealm(shop))
	uassert.True(t, RecordWithNote(cross(cur), "noted", "1", "opening price"))
	uassert.True(t, RecordWithNote(cross(cur), "noted", "2", "beans got *dearer*"))
	uassert.False(t, RecordWithNote(cross(cur), "noted", "3", "two\nlines"))
	uassert.False(t, RecordWithNote(cross(cur), "noted", "3", strings.Repeat("a", maxText+1)))
	page := Render("f/" + itoa(facts.Get(shop+":noted").(*fact).id))
	has(t, page, "opening price")
	has(t, page, "beans got")
	hasNot(t, page, "*dearer*")
}

func TestWarnsBeforeAReportGoesStale(cur realm, t *testing.T) {
	testing.SetRealm(testing.NewUserRealm(alice))
	id := Publish(cross(cur), "Aging", "Some text.")
	n := AddClaim(cross(cur), id, "c", shop+":aging", "is", "1", 10)
	testing.SetRealm(testing.NewCodeRealm(shop))
	Record(cross(cur), "aging", "1")
	testing.SkipHeights(7)
	hasNot(t, Render("a/"+itoa(id)), "goes stale in")
	testing.SkipHeights(1)
	uassert.Equal(t, "TRUE", Status(id, n)) // a warning is not a verdict
	has(t, Render("a/"+itoa(id)), "goes stale in 2 blocks")
	has(t, Render("json/"+itoa(id)), `"left":2`)
}

func TestStatusAtAnEarlierBlock(cur realm, t *testing.T) {
	testing.SetRealm(testing.NewUserRealm(alice))
	id := Publish(cross(cur), "Past", "Some text.")
	n := AddClaim(cross(cur), id, "c", shop+":past", "is", "1", 0)
	c := AddConclusion(cross(cur), id, "so", itoa(id)+"."+itoa(n))
	start := runtime.ChainHeight()
	testing.SkipHeights(5)
	testing.SetRealm(testing.NewCodeRealm(shop))
	Record(cross(cur), "past", "1")
	hasNot(t, Render("a/"+itoa(id)), "?at=") // a first report is not a change
	testing.SkipHeights(5)
	Record(cross(cur), "past", "2")
	testing.SkipHeights(5)
	uassert.Equal(t, "NO DATA", StatusAt(id, n, start+4))
	uassert.Equal(t, "TRUE", StatusAt(id, n, start+5))
	uassert.Equal(t, "TRUE", StatusAt(id, c, start+9))
	uassert.Equal(t, "UNSUPPORTED", StatusAt(id, c, start+10))
	uassert.Equal(t, Status(id, n), StatusAt(id, n, start+1000))
	uassert.Equal(t, "", StatusAt(id, n, 0))
	has(t, Render("a/"+itoa(id)), "?at="+num(start+9))
	has(t, Render("a/"+itoa(id)+"?at="+num(start+9)), "TRUE: c")
}

func TestConclusionOnABrokenClaim(cur realm, t *testing.T) {
	testing.SetRealm(testing.NewUserRealm(alice))
	id := Publish(cross(cur), "Fallback", "Some text.")
	n := AddClaim(cross(cur), id, "The main door is open", shop+":door", "is", "open", 0)
	c := AddConclusion(cross(cur), id, "Use the side door", "!"+itoa(id)+"."+itoa(n))
	uassert.Equal(t, "NO DATA", Status(id, c))
	testing.SetRealm(testing.NewCodeRealm(shop))
	Record(cross(cur), "door", "open")
	uassert.Equal(t, "UNSUPPORTED", Status(id, c))
	Record(cross(cur), "door", "shut")
	uassert.Equal(t, "TRUE", Status(id, c))
	has(t, Render("a/"+itoa(id)), "must not hold")
	has(t, Render("json/"+itoa(id)), `"not":true`)
}

func TestDeadline(cur realm, t *testing.T) {
	testing.SetRealm(testing.NewUserRealm(alice))
	id := Publish(cross(cur), "Until", "Some text.")
	soon := time.Now().Add(20 * time.Second).UTC().Format(time.RFC3339)
	n := AddDeadline(cross(cur), id, "Submissions are open", soon)
	uassert.Equal(t, "TRUE", Status(id, n))
	has(t, Render("a/"+itoa(id)), "Holds until **"+strings.ReplaceAll(soon, "-", "\\-")+"**")
	has(t, Render("json/"+itoa(id)), `"until":"`+soon+`"`)
	testing.SkipHeights(10)
	uassert.Equal(t, "NO LONGER TRUE", Status(id, n))
	uassert.Equal(t, "NO DATA", StatusAt(id, n, 1)) // the time of an old block is not known
	uassert.AbortsWithMessage(t, cur, `the deadline must be in the future`, func() { AddDeadline(cross(cur), id, "c", "2001-01-01T00:00:00Z") })
	uassert.AbortsWithMessage(t, cur, `the deadline must look like "2026-12-31T23:59:59Z"`, func() { AddDeadline(cross(cur), id, "c", "tomorrow") })
}

func TestFactPageShowsEverythingThatBreaks(cur realm, t *testing.T) {
	testing.SetRealm(testing.NewUserRealm(alice))
	id := Publish(cross(cur), "Base", "Some text.")
	n := AddClaim(cross(cur), id, "root claim", shop+":impact", "is", "1", 0)
	testing.SetRealm(testing.NewUserRealm(bob))
	other := Publish(cross(cur), "Above", "Some text.")
	mid := AddConclusion(cross(cur), other, "middle", itoa(id)+"."+itoa(n))
	top := AddConclusion(cross(cur), other, "top", itoa(other)+"."+itoa(mid))
	testing.SetRealm(testing.NewCodeRealm(shop))
	Record(cross(cur), "impact", "2")

	f := facts.Get(shop + ":impact").(*fact)
	page := Render("f/" + itoa(f.id))
	has(t, page, "- NO LONGER TRUE: root claim")
	has(t, page, "\n  - UNSUPPORTED: middle")
	has(t, page, "\n    - UNSUPPORTED: top")
	has(t, Render("a/"+itoa(other)), "Root cause: [root claim]")

	testing.SetRealm(testing.NewUserRealm(bob))
	RemoveClaim(cross(cur), other, top)
	hasNot(t, Render("f/"+itoa(f.id)), "top")
	RemoveClaim(cross(cur), other, mid)
	hasNot(t, Render("f/"+itoa(f.id)), "middle")
}

// Anyone can stack conclusions on a claim, so the page must not grow with them.
func TestImpactListIsBounded(cur realm, t *testing.T) {
	testing.SetRealm(testing.NewUserRealm(alice))
	id := Publish(cross(cur), "Popular", "Some text.")
	n := AddClaim(cross(cur), id, "popular", shop+":popular", "is", "1", 0)
	for i := 0; i < 4; i++ {
		spam := Publish(cross(cur), "Spam", "x")
		for j := 0; j < maxClaims; j++ {
			AddConclusion(cross(cur), spam, "so", itoa(id)+"."+itoa(n))
		}
	}
	page := Render("f/" + itoa(facts.Get(shop+":popular").(*fact).id))
	uassert.Equal(t, maxImpact, strings.Count(page, ", in ["))
	has(t, page, "and more")
}

func TestOnlyTheOwnerPicks(cur realm, t *testing.T) {
	owner = alice
	testing.SetRealm(testing.NewUserRealm(alice))
	id := Publish(cross(cur), "Worth reading", "Some text.")
	hasNot(t, Render(""), "## Picked")
	Pick(cross(cur), id, true)
	Pick(cross(cur), id, true)
	uassert.Equal(t, 1, len(picks))
	has(t, Render(""), "## Picked")
	has(t, Render("json"), `"picks":[`+itoa(id)+`]`)
	uassert.AbortsWithMessage(t, cur, "no such article", func() { Pick(cross(cur), 99999, true) })
	Pick(cross(cur), id, false)
	uassert.Equal(t, 0, len(picks))
	testing.SetRealm(testing.NewUserRealm(bob))
	uassert.AbortsWithMessage(t, cur, "only the owner of Kini can do this", func() { Pick(cross(cur), id, true) })
}

func TestFactPageStartsAClaim(cur realm, t *testing.T) {
	testing.SetRealm(testing.NewCodeRealm(shop))
	Record(cross(cur), "start", "7")
	id := itoa(facts.Get(shop + ":start").(*fact).id)
	has(t, Render("f/"+id), home+":new?fact="+id)
	page := Render("new?fact=" + id)
	has(t, page, `value="`+shop+`:start"`)
	has(t, page, `value="7"`)
	hasNot(t, Render("new"), `value="`+shop)
}

func TestPagesDoNotPanic(cur realm, t *testing.T) {
	urequire.NotPanics(t, cur, func() {
		for _, p := range []string{"", "?page=99", "?page=-1", "a/0", "a/x", "a/999", "a/1/edit", "f", "f/0", "f/1", "new", "new?fact=x", "a/1?at=1", "a/1?at=x", "docs", "nope", "a/"} {
			if Render(p) == "" {
				t.Errorf("empty page for %q", p)
			}
		}
	})
}

func TestTextShowsLiveValues(cur realm, t *testing.T) {
	testing.SetRealm(testing.NewCodeRealm("gno.land/r/test/live"))
	Record(cross(cur), "price", "25000")
	Record(cross(cur), "evil", "# x [y](z) <b>")
	id := Publish(cross(cur), "Live", "It costs {{gno.land/r/test/live:price}} today.\n\n{{gno.land/r/test/live:evil}}\n\n{{gno.land/r/test/live:none}} {{not a key}} {{open")
	url := "](" + home + ":f/" + itoa(facts.Get("gno.land/r/test/live:price").(*fact).id) + ")"
	page := Render("a/" + itoa(id))
	has(t, page, "It costs [25000"+url+" today.")
	has(t, page, "(not reported yet) {{not a key}} {{open")
	hasNot(t, page, "[y](z)")
	hasNot(t, page, "<b>")
	has(t, Render("json/"+itoa(id)), `"live":[{"fact":"gno.land/r/test/live:price","value":"25000","factID":`)

	testing.SkipHeights(5)
	Record(cross(cur), "price", "30000")
	has(t, Render("a/"+itoa(id)), "It costs [30000"+url)
	hasNot(t, Render("a/"+itoa(id)), "25000")
	has(t, Render("a/"+itoa(id)+"?at="+num(runtime.ChainHeight()-1)), "It costs [25000"+url)
	uassert.Equal(t, 0, len(facts.Get("gno.land/r/test/live:price").(*fact).citedBy))
	uassert.False(t, facts.Has("gno.land/r/test/live:none")) // reading creates nothing
}

func TestClaimWithinARange(cur realm, t *testing.T) {
	testing.SetRealm(testing.NewCodeRealm("gno.land/r/test/range"))
	id := Publish(cross(cur), "Range", "Some text.")
	n := AddClaim(cross(cur), id, "About 100", "gno.land/r/test/range:n", "within", "98..102", 0)
	for _, in := range [][2]string{{"98", "TRUE"}, {"101.5", "TRUE"}, {"102.1", "NO LONGER TRUE"}, {"x", "NO DATA"}} {
		Record(cross(cur), "n", in[0])
		uassert.Equal(t, in[1], Status(id, n), in[0])
	}
	has(t, Render("a/"+itoa(id)), "is between **98** and **102**")
	for _, bad := range []string{"98", "102..98", "a..b", "1..2..3", "gno.land/r/test/range:m"} {
		uassert.AbortsWithMessage(t, cur, "within needs two numbers, such as 98..102", func() {
			AddClaim(cross(cur), id, "x", "gno.land/r/test/range:n", "within", bad, 0)
		})
	}
}

func TestClaimKnowsSinceWhen(cur realm, t *testing.T) {
	testing.SetRealm(testing.NewCodeRealm("gno.land/r/test/since"))
	Record(cross(cur), "n", "1")
	testing.SkipHeights(5)
	id := Publish(cross(cur), "Since", "Some text.")
	AddClaim(cross(cur), id, "At most 2", "gno.land/r/test/since:n", "at-most", "2", 0)
	added := runtime.ChainHeight()
	has(t, Render("a/"+itoa(id)), "True since block "+num(added)+", when the claim was added")

	testing.SkipHeights(5)
	Record(cross(cur), "n", "2") // a change that does not break it
	testing.SkipHeights(5)
	Record(cross(cur), "n", "3")
	broke := runtime.ChainHeight()
	testing.SkipHeights(5)
	Record(cross(cur), "n", "4")
	page := Render("a/" + itoa(id))
	has(t, page, "It stopped being true at block "+num(broke)+", "+num(broke-added)+" blocks after the claim was added")
	has(t, Render("json/"+itoa(id)), `"added":`+num(added)+`,"since":`+num(broke))

	testing.SkipHeights(5)
	Record(cross(cur), "n", "2")
	has(t, Render("a/"+itoa(id)), "True since block "+num(runtime.ChainHeight())+".")
}

func TestRequireStopsTheCaller(cur realm, t *testing.T) {
	testing.SetRealm(testing.NewCodeRealm("gno.land/r/test/require"))
	Record(cross(cur), "n", "1")
	id := Publish(cross(cur), "Require", "Some text.")
	n := AddClaim(cross(cur), id, "n is one", "gno.land/r/test/require:n", "is", "1", 0)
	Require(id, n)
	Record(cross(cur), "n", "2")
	uassert.PanicsWithMessage(t, cur, "claim "+itoa(id)+".1 does not hold: NO LONGER TRUE", func() { Require(id, n) })
	uassert.PanicsWithMessage(t, cur, "claim 9999.1 does not exist", func() { Require(9999, 1) })
}

func TestFactsJSON(cur realm, t *testing.T) {
	testing.SetRealm(testing.NewCodeRealm("gno.land/r/test/fjson"))
	RecordWithNote(cross(cur), "n", "1", "first")
	testing.SkipHeights(1)
	RecordWithNote(cross(cur), "n", `2"`, "second")
	has(t, Render("json/f"), `"key":"gno.land/r/test/fjson:n","value":"2\""`)
	id := itoa(facts.Get("gno.land/r/test/fjson:n").(*fact).id)
	page := Render("json/f/" + id)
	has(t, page, `"history":[{"value":"1","note":"first","height":`)
	has(t, page, `{"value":"2\"","note":"second"`)
	uassert.Equal(t, "null", Render("json/f/9999"))
}

func TestOneRealmCannotFloodTheFrontPage(cur realm, t *testing.T) {
	testing.SetRealm(testing.NewUserRealm(alice))
	id := Publish(cross(cur), "Flood", "Some text.")
	AddClaim(cross(cur), id, "x", "gno.land/r/test/quiet:n", "is", "1", 0)
	for i := 0; i < maxRecent+2; i++ {
		AddClaim(cross(cur), id, "x", "gno.land/r/test/loud:n"+itoa(i), "is", "1", 0)
	}
	testing.SetRealm(testing.NewCodeRealm("gno.land/r/test/quiet"))
	Record(cross(cur), "n", "1")
	Record(cross(cur), "n", "2")
	testing.SetRealm(testing.NewCodeRealm("gno.land/r/test/loud"))
	for i := 0; i < maxRecent+2; i++ {
		Record(cross(cur), "n"+itoa(i), "1")
		Record(cross(cur), "n"+itoa(i), "2")
	}
	uassert.Equal(t, maxPerRealm, strings.Count(Render("json"), `"fact":"gno.land/r/test/loud:`)-maxRecent-2)
	has(t, Render("json"), `"fact":"gno.land/r/test/quiet:n","factID":`)
}

// A paragraph that cites a claim is struck out on gno.land too, with the reason.
func TestParagraphsStrikeThemselvesOut(cur realm, t *testing.T) {
	testing.SetRealm(testing.NewCodeRealm(shop))
	Record(cross(cur), "strike", "1")
	testing.SetRealm(testing.NewUserRealm(alice))
	id := Publish(cross(cur), "Strike", "Always here.\n\nOnly while one. [claim 1]\n\n```\ncode [claim 1]\n\nmore\n```\n\nWas ~~old~~ [claim 1]\n\nGone [claim 9], not a [claim x].")
	AddClaim(cross(cur), id, "one", shop+":strike", "is", "1", 0)
	page := Render("a/" + itoa(id))
	hasNot(t, page, "~~Only")
	has(t, page, "~~\n\n> [!CAUTION] The paragraph above rests on claim "+itoa(id)+".9, which was removed\n\n")

	testing.SetRealm(testing.NewCodeRealm(shop))
	testing.SkipHeights(5)
	Record(cross(cur), "strike", "2")
	page = Render("a/" + itoa(id))
	has(t, page, "~~Only while one. \\[claim 1\\]~~\n\n> [!CAUTION] The paragraph above rests on claim "+itoa(id)+".1, which is NO LONGER TRUE\n\n")
	has(t, page, "\n\nAlways here.\n\n")
	has(t, page, "code [claim 1]\n\nmore\n") // code is left alone
	has(t, page, "\n\nWas ~~old~~ \\[claim 1\\]\n\n> [!CAUTION]")
	hasNot(t, Render("a/"+itoa(id)+"?at="+num(runtime.ChainHeight()-1)), "~~Only") // it held back then
}

func TestEditorsCanWriteButNotInvite(cur realm, t *testing.T) {
	testing.SetRealm(testing.NewUserRealm(alice))
	id := Publish(cross(cur), "Team", "Some text.")
	testing.SetRealm(testing.NewUserRealm(bob))
	uassert.AbortsWithMessage(t, cur, "only the author and the editors can change this article", func() { Edit(cross(cur), id, "Mine", "x") })
	uassert.AbortsWithMessage(t, cur, "only the author can choose editors", func() { SetEditor(cross(cur), id, bob, true) })

	testing.SetRealm(testing.NewUserRealm(alice))
	uassert.AbortsWithMessage(t, cur, "the editor must be a valid address other than the author", func() { SetEditor(cross(cur), id, alice, true) })
	uassert.AbortsWithMessage(t, cur, "the editor must be a valid address other than the author", func() { SetEditor(cross(cur), id, "x", true) })
	SetEditor(cross(cur), id, bob, true)
	SetEditor(cross(cur), id, bob, true) // twice is once
	uassert.Equal(t, 1, len(getArticle(id).editors))
	has(t, Render("a/"+itoa(id)), "with "+bob.String())
	has(t, Render("json/"+itoa(id)), `"editors":["`+bob.String()+`"]`)

	testing.SetRealm(testing.NewUserRealm(bob))
	Edit(cross(cur), id, "Ours", "Better text.")
	uassert.Equal(t, "Ours", Title(id))
	uassert.AbortsWithMessage(t, cur, "only the author can choose editors", func() { SetEditor(cross(cur), id, testutils.TestAddress("carol"), true) })
	SetEditor(cross(cur), id, bob, false) // an editor may leave
	uassert.AbortsWithMessage(t, cur, "only the author and the editors can change this article", func() { Edit(cross(cur), id, "Mine", "x") })

	testing.SetRealm(testing.NewUserRealm(alice))
	for i := 0; i < maxEditors; i++ {
		SetEditor(cross(cur), id, testutils.TestAddress("e"+itoa(i)), true)
	}
	uassert.AbortsWithMessage(t, cur, "an article can have at most 10 editors", func() { SetEditor(cross(cur), id, bob, true) })
}

// The owner can hand over, for example to a multisig, but only to somebody who
// shows that they hold the key.
func TestOwnershipChangesHandsInTwoSteps(cur realm, t *testing.T) {
	before := owner
	testing.SetRealm(testing.NewUserRealm(bob))
	uassert.AbortsWithMessage(t, cur, "only the owner of Kini can do this", func() { OfferOwnership(cross(cur), bob) })
	uassert.AbortsWithMessage(t, cur, "Kini was not offered to you", func() { AcceptOwnership(cross(cur)) })
	testing.SetRealm(testing.NewUserRealm(before))
	OfferOwnership(cross(cur), bob)
	uassert.Equal(t, before, owner)
	testing.SetRealm(testing.NewUserRealm(bob))
	AcceptOwnership(cross(cur))
	uassert.Equal(t, bob, owner)
	uassert.AbortsWithMessage(t, cur, "Kini was not offered to you", func() { AcceptOwnership(cross(cur)) })
	OfferOwnership(cross(cur), before)
	testing.SetRealm(testing.NewUserRealm(before))
	AcceptOwnership(cross(cur))
}

// An article that claims nothing can be read, but the front page skips it.
func TestFrontPageSkipsArticlesWithoutClaims(cur realm, t *testing.T) {
	testing.SetRealm(testing.NewUserRealm(alice))
	Publish(cross(cur), "Buy my coin", "Now!")
	hasNot(t, Render(""), "Buy my coin")
	has(t, Render("all"), "Buy my coin")
}

func TestTimelineAndReplay(cur realm, t *testing.T) {
	testing.SetRealm(testing.NewCodeRealm(shop))
	Record(cross(cur), "tl", "1")
	testing.SetRealm(testing.NewUserRealm(alice))
	id := Publish(cross(cur), "Timeline", "It is {{"+shop+":tl}}.")
	AddClaim(cross(cur), id, "one", shop+":tl", "is", "1", 0)
	AddConclusion(cross(cur), id, "so", itoa(id)+".1")
	AddDeadline(cross(cur), id, "not yet", "2999-01-01T00:00:00Z")
	start := runtime.ChainHeight()
	testing.SetRealm(testing.NewCodeRealm(shop))
	testing.SkipHeights(10)
	RecordWithNote(cross(cur), "tl", "2", "why not")
	testing.SkipHeights(10)
	Record(cross(cur), "tl", "3") // still not 1
	testing.SkipHeights(10)
	Record(cross(cur), "tl", "1")

	got := Render("json/" + itoa(id))
	has(t, got, `"flips":[[`+num(start)+`,"TRUE"],[`+num(start+10)+`,"NO LONGER TRUE"],[`+num(start+30)+`,"TRUE"]]`)
	has(t, got, `"flips":[[`+num(start)+`,"TRUE"],[`+num(start+10)+`,"UNSUPPORTED"],[`+num(start+30)+`,"TRUE"]]`)

	then := Render("json/" + itoa(id) + "?at=" + num(start+15))
	has(t, then, `"at":`+num(start+15))
	has(t, then, `"live":[{"fact":"`+shop+`:tl","value":"2"`)
	has(t, then, `"status":"NO LONGER TRUE"`)
	has(t, then, `"now":"2","note":"why not"`)
	has(t, then, `"text":"not yet","status":"TRUE"`) // a deadline still ahead was ahead then too
	hasNot(t, then, "flips")
	uassert.Equal(t, "TRUE", StatusAt(id, 3, start))
	has(t, Render("a/"+itoa(id)), "reported at block "+num(start+30))
}

// Backticks inside a line, or a fence right under it, do not hide a broken claim.
func TestFencesDoNotHideABrokenClaim(cur realm, t *testing.T) {
	testing.SetRealm(testing.NewUserRealm(alice))
	id := Publish(cross(cur), "Fences", "Use ``` here.\n\nFalse one [claim 7]\n\n~~~\n```\n\n[claim 7]\n~~~\n\nFalse two [claim 7]\n\nFalse three [claim 7]\n```\nx\n\ny\n```\n\nFalse four [claim 7]")
	page := Render("a/" + itoa(id))
	has(t, page, "~~False one \\[claim 7\\]~~")
	has(t, page, "~~False two \\[claim 7\\]~~")
	has(t, page, "> [!CAUTION] The text below rests on claim "+itoa(id)+".7, which was removed\n\nFalse three")
	has(t, page, "~~False four \\[claim 7\\]~~")
	uassert.Equal(t, 4, strings.Count(page, "[!CAUTION]"))
}

// A stranger who reports many facts cannot hide those of another realm.
func TestFactsOfOneRealm(cur realm, t *testing.T) {
	testing.SetRealm(testing.NewCodeRealm("gno.land/r/test/few"))
	Record(cross(cur), "one", "1")
	Record(cross(cur), "two", "2")
	testing.SetRealm(testing.NewCodeRealm("gno.land/r/test/few2"))
	for i := 0; i < 120; i++ {
		Record(cross(cur), "n"+itoa(i), "x")
	}
	hasNot(t, Render("json/f"), "gno.land/r/test/few:one")
	uassert.Equal(t, 100, strings.Count(Render("json/f"), `"key"`))
	got := Render("json/f?of=gno.land/r/test/few")
	uassert.Equal(t, 2, strings.Count(got, `"key"`))
	has(t, got, `"gno.land/r/test/few:two","value":"2"`)
	uassert.Equal(t, "[]", Render("json/f?of=gno.land/r/test/none"))
}

// The worst articles somebody could write, for the tests below. A node answers a
// question with at most 3 billion gas. Run "gno test -v" and look at what they
// use: 1.6 billion at most on 16 December 2026, without reads from the store.
func TestWorstPages(cur realm, t *testing.T) {
	testing.SetRealm(testing.NewCodeRealm(shop))
	long := strings.Repeat("9", maxValue-1)
	for i := 0; i < maxHistory+2; i++ {
		for _, name := range []string{"busy1", "busy2"} {
			RecordWithNote(cross(cur), name, long+itoa(i%10), strings.Repeat("n", maxText))
		}
		testing.SkipHeights(1)
	}
	testing.SetRealm(testing.NewUserRealm(alice))
	base := Publish(cross(cur), "Base", "Some text.")
	for i := 0; i < maxClaims; i++ {
		AddClaim(cross(cur), base, "c", shop+":busy"+itoa(1+i%2), "at-least", "5", 0)
	}
	top := Publish(cross(cur), "Top", "Some text.")
	rests := ""
	for i := 1; i < maxWeight; i++ {
		rests += itoa(base) + "." + itoa(i) + ","
	}
	for i := 0; i < maxClaims; i++ {
		AddConclusion(cross(cur), top, "s", rests[:len(rests)-1])
	}
	// the story of a claim starts where it was added, so move that to the start
	for _, id := range []int{base, top} {
		for _, s := range getArticle(id).claims {
			s.added = 1
		}
	}
	worst = []string{"a/" + itoa(base), "json/" + itoa(base), "a/" + itoa(top), "json/" + itoa(top)}
}

// One page per test, because "gno test -v" counts the gas of a test.
var worst []string

func TestWorstPage1(t *testing.T) { Render(worst[0]) }
func TestWorstPage2(t *testing.T) { Render(worst[1]) }
func TestWorstPage3(t *testing.T) { Render(worst[2]) }
func TestWorstPage4(t *testing.T) { Render(worst[3]) }
func TestWorstPage5(t *testing.T) { Render("") }
func TestWorstPage6(t *testing.T) { Render("json") }
