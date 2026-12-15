var __files = scriptArgs.slice(0);
load("base.js");
for (var f of __files) load(f);
var __scores = [];
BenchmarkSuite.RunSuites({
  NotifyResult: function (name, result) { print(name + " " + result); },
  NotifyError: function (name, error) { print(name + " ERROR " + error); },
  NotifyScore: function (score) { }
});
