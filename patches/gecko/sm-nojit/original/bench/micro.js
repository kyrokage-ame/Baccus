function loopSum(n) { var s = 0; for (var i = 0; i < n; i++) s += i; return s; }
function arrSum(a) { var s = 0; for (var i = 0; i < a.length; i++) s += a[i]; return s; }
function propRead(o, n) { var s = 0; for (var i = 0; i < n; i++) s += o.x + o.y; return s; }
function Pt(x, y) { this.x = x; this.y = y; }
Pt.prototype.add = function (o) { return new Pt(this.x + o.x, this.y + o.y); };
function objAlloc(n) { var p = new Pt(0, 0); var q = new Pt(1, 2); for (var i = 0; i < n; i++) p = p.add(q); return p.x; }
function fib(n) { return n < 2 ? n : fib(n - 1) + fib(n - 2); }
function strCat(n) { var s = ""; for (var i = 0; i < n; i++) s += String.fromCharCode(97 + (i % 26)); return s.length; }
function closures(n) { var c = 0; var f = function () { c++; }; for (var i = 0; i < n; i++) f(); return c; }
function sortArr(n) { var a = []; for (var i = 0; i < n; i++) a.push((i * 7919) % 10007); a.sort(function (x, y) { return x - y; }); return a[0]; }
var tests = [
  ["loop", function () { return loopSum(3e7); }],
  ["array", function () { var a = []; for (var i = 0; i < 1e6; i++) a.push(i); var t = 0; for (var k = 0; k < 20; k++) t += arrSum(a); return t; }],
  ["prop", function () { return propRead({ x: 1, y: 2 }, 1e7); }],
  ["alloc", function () { return objAlloc(3e6); }],
  ["fib", function () { return fib(30); }],
  ["string", function () { return strCat(2e6); }],
  ["closure", function () { return closures(1e7); }],
  ["sort", function () { return sortArr(3e5); }],
];
var only = scriptArgs[0];
for (var [name, fn] of tests) {
  if (only && only != name) continue;
  var t0 = dateNow(); var r = fn(); var t1 = dateNow();
  print(name + " " + (t1 - t0).toFixed(1) + " ms");
}
