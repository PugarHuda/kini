package claim

import (
	"strconv"
	"testing"
)

func TestEvaluate(t *testing.T) {
	tests := []struct {
		name, value, op, want string
		age, maxAge           int64
		status                Status
	}{
		{"equal number", "25000", Is, "25000", 0, 0, True},
		{"equal number, other spelling", "25000.0", Is, "25000", 0, 0, True},
		{"changed number", "30000", Is, "25000", 0, 0, False},
		{"equal text", "open", Is, "open", 0, 0, True},
		{"different text", "closed", Is, "open", 0, 0, False},
		{"is not", "closed", IsNot, "open", 0, 0, True},
		{"is not, but is", "open", IsNot, "open", 0, 0, False},
		{"at least, above", "17", AtLeast, "15", 0, 0, True},
		{"at least, equal", "15", AtLeast, "15", 0, 0, True},
		{"at least, below", "9", AtLeast, "15", 0, 0, False},
		{"at most, below", "9", AtMost, "15", 0, 0, True},
		{"at most, above", "17", AtMost, "15", 0, 0, False},
		{"text where a number is needed", "many", AtLeast, "15", 0, 0, NoData},
		{"within, inside", "100.5", Within, "98..102", 0, 0, True},
		{"within, at the end", "98", Within, "98..102", 0, 0, True},
		{"within, outside", "97.9", Within, "98..102", 0, 0, False},
		{"within, negative", "-3", Within, "-5..-1", 0, 0, True},
		{"within, old", "100", Within, "98..102", 9, 5, Stale},
		{"within, text", "many", Within, "98..102", 0, 0, NoData},
		{"within, no range", "1", Within, "1", 0, 0, NoData},
		{"within, backwards", "1", Within, "2..1", 0, 0, NoData},
		{"unknown operator", "1", "roughly", "1", 0, 0, NoData},
		{"at the age limit", "1", Is, "1", 100, 100, True},
		{"past the age limit", "1", Is, "1", 101, 100, Stale},
		{"stale wins over a mismatch", "2", Is, "1", 101, 100, Stale},
	}
	for _, tt := range tests {
		if got := Evaluate(tt.value, tt.op, tt.want, tt.age, tt.maxAge); got != tt.status {
			t.Errorf("%s: got %s, want %s", tt.name, got, tt.status)
		}
	}
}

func TestCompare(t *testing.T) {
	tests := []struct {
		a, b string
		cmp  int
		ok   bool
	}{
		{"10", "9", 1, true}, // not text order
		{"-10", "-9", -1, true},
		{"-1", "1", -1, true},
		{"-0", "0", 0, true},
		{"007", "7", 0, true},
		{"1.5", "1.25", 1, true},
		{"0.1", "0.10", 0, true},
		{"99999999999999999999999999", "99999999999999999999999998", 1, true}, // beyond int64
		{"", "1", 0, false},
		{"-", "1", 0, false},
		{"1.", "1", 0, false},
		{".5", "1", 0, false},
		{"1e3", "1000", 0, false},
		{"1,000", "1000", 0, false},
	}
	for _, tt := range tests {
		cmp, ok := Compare(tt.a, tt.b)
		if cmp != tt.cmp || ok != tt.ok {
			t.Errorf("Compare(%q, %q) = %d, %v", tt.a, tt.b, cmp, ok)
		}
	}
}

func TestConclude(t *testing.T) {
	for _, c := range []struct {
		premises []Status
		want     Status
	}{
		{nil, NoData},
		{[]Status{True, True}, True},
		{[]Status{True, Stale}, Stale},
		{[]Status{Stale, NoData, True}, NoData},
		{[]Status{NoData, Stale, False}, Unsupported},
		{[]Status{True, Unsupported}, Unsupported},
	} {
		if got := Conclude(c.premises...); got != c.want {
			t.Errorf("Conclude(%v) = %v, want %v", c.premises, got, c.want)
		}
	}
}

func TestNot(t *testing.T) {
	for in, want := range map[Status]Status{True: False, False: True, Unsupported: Unsupported, Stale: Stale, NoData: NoData} {
		if got := Not(in); got != want {
			t.Errorf("Not(%v) = %v, want %v", in, got, want)
		}
	}
}

// TestPropertiesHoldForManyNumbers checks the comparisons against float64 on
// thousands of generated decimals, the way a fuzzer would, but repeatably.
func TestPropertiesHoldForManyNumbers(t *testing.T) {
	seed := uint64(20261216)
	next := func(n uint64) uint64 { seed = seed*6364136223846793005 + 1442695040888963407; return (seed >> 33) % n }
	number := func() string {
		s := strconv.FormatUint(next(1000000), 10)
		if next(2) == 0 {
			s += "." + strconv.FormatUint(next(1000), 10)
		}
		if next(3) == 0 {
			s = "-" + s
		}
		return s
	}
	for i := 0; i < 2000; i++ {
		a, b := number(), number()
		fa, _ := strconv.ParseFloat(a, 64)
		fb, _ := strconv.ParseFloat(b, 64)
		want := 0
		if fa < fb {
			want = -1
		} else if fa > fb {
			want = 1
		}
		got, ok := Compare(a, b)
		back, _ := Compare(b, a)
		if !ok || got != want || back != -want {
			t.Fatalf("Compare(%s, %s) = %d, %v; reversed %d; want %d", a, b, got, ok, back, want)
		}
		least, most := Evaluate(a, AtLeast, b, 0, 0), Evaluate(a, AtMost, b, 0, 0)
		if (least == True) != (want >= 0) || (most == True) != (want <= 0) {
			t.Fatalf("%s against %s: at-least %v, at-most %v", a, b, least, most)
		}
		if (Evaluate(a, Is, b, 0, 0) == True) != (want == 0) {
			t.Fatalf("%s is %s: wrong", a, b)
		}
		c := number()
		in := Evaluate(c, Within, a+".."+b, 0, 0) == True
		if lowHigh := Evaluate(c, AtLeast, a, 0, 0) == True && Evaluate(c, AtMost, b, 0, 0) == True; in != lowHigh {
			t.Fatalf("%s within %s..%s = %v", c, a, b, in)
		}
		if Evaluate(a, AtLeast, b, 2, 1) != Stale {
			t.Fatalf("old data was trusted")
		}
	}
}

// TestSpecTables checks every row of the tables in SPEC.md. Change both together.
func TestSpecTables(t *testing.T) {
	all := []Status{True, False, Stale, NoData, Unsupported}
	// table 2: "!" in front of a claim
	for i, want := range []Status{False, True, Stale, NoData, Unsupported} {
		if got := Not(all[i]); got != want {
			t.Errorf("Not(%v) = %v, want %v", all[i], got, want)
		}
	}
	// table 3: a conclusion on two claims, row by row
	want := [][]Status{
		{True, Unsupported, Stale, NoData, Unsupported},
		{Unsupported, Unsupported, Unsupported, Unsupported, Unsupported},
		{Stale, Unsupported, Stale, NoData, Unsupported},
		{NoData, Unsupported, NoData, NoData, Unsupported},
		{Unsupported, Unsupported, Unsupported, Unsupported, Unsupported},
	}
	for i, a := range all {
		for j, b := range all {
			if got := Conclude(a, b); got != want[i][j] {
				t.Errorf("Conclude(%v, %v) = %v, want %v", a, b, got, want[i][j])
			}
			if Conclude(a, b) != Conclude(b, a) || Conclude(a, b) != Conclude(a, b, b) {
				t.Errorf("the order or a repeat of %v and %v matters", a, b)
			}
		}
	}
}
