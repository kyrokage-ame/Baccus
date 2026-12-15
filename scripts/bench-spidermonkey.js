function now() { return Date.now(); }
function fib(n) { return n < 2 ? n : fib(n - 1) + fib(n - 2); }
let t0 = now(); let s = 0;
for (let i = 0; i < 200; i++) s += fib(20);
print("fib20x200 ms=" + (now() - t0) + " s=" + s);
t0 = now(); s = 0;
for (let i = 0; i < 5000000; i++) s += Math.sqrt(i) * 1.5;
print("loop5m ms=" + (now() - t0) + " s=" + s.toFixed(1));
t0 = now(); let a = [];
for (let i = 0; i < 300000; i++) a.push({ x: i, y: "str" + (i % 1000), z: [i, i + 1] });
let sum = 0; for (let i = 0; i < a.length; i++) sum += a[i].x;
print("alloc300k ms=" + (now() - t0) + " sum=" + sum);
t0 = now(); let str = "";
for (let i = 0; i < 100000; i++) str += "abc" + (i % 97);
print("string100k ms=" + (now() - t0) + " len=" + str.length);
t0 = now(); let re = /([a-z]+)(\d+)-([A-Z]{2})/g; let m = 0;
for (let i = 0; i < 100000; i++) { re.lastIndex = 0; if (re.exec("hello123-AB world456-CD")) m++; }
print("regexp100k ms=" + (now() - t0) + " m=" + m);
t0 = now(); let obj = {}; for (let i = 0; i < 50000; i++) obj["k" + i] = i;
let ks = Object.keys(obj).length;
print("obj50k ms=" + (now() - t0) + " keys=" + ks);
if (typeof gc === "function") { t0 = now(); gc(); print("gc ms=" + (now() - t0)); }
