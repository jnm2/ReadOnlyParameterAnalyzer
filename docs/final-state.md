# The final state

The analyzer and this repository follow the [principles](principles.md). This file says how we can tell. Until all of it is true, it's what every change works towards.

## The analyzer

- **It matches a `readonly` field.** The specification says what to expect. The newest released compiler shows how it plays out, by compiling the same snippets with a parameter and with a real `readonly` field, and running them if it accepts them. This is done for every version of C# from 7.3 to the latest in which they are valid. Every result that differs is explained, either by the list of differences in the principles or by a compiler that deviates from the specification. Adding an explanation is not a way to make a test pass.
- **No supported compiler leaves a hole.** The same snippets are compiled with the compiler of every supported SDK, in Debug and in Release. The compiled code never changes a parameter without a report, and it never changes one after a fix.
- **Its fixes are complete.** For each kind of report, a test shows the fix, or why there is none. Fixed code compiles, isn't reported anymore, and does what it would do with a `readonly` field. This is checked for single fixes and for Fix All.
- **Its package works.** It has been installed and used with every SDK that Microsoft supports, and each of them loaded the build that is meant for it.

## The repository

- Every file is needed to ship, build, test, explain or license the package.
- Breaking any rule on purpose makes a test fail.
- GitHub runs the tests for every pull request.
- Someone who only has the repository can find each rule, its reason, its code and its test.
- A design file only gets shorter if a reviewer who has nothing else still finds the same mistakes with it, without having to read more of the source.

## The history

- It's linear and goes in small steps. Every commit builds and passes its tests.
- Refactorings have their own commits, and messages explain why.
- It leads to the final design. Ideas that were given up on the way don't appear.
