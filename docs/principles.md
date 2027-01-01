# Design principles

## A `[ReadOnly]` parameter behaves like a `readonly` field

If C# doesn't allow something for a `readonly` field, the analyzer reports it for the parameter. If C# allows it, so does the analyzer. Where C# would silently work on a copy of the field, the code has to make that copy itself, because the analyzer can't change what is compiled.

The C# specification decides what is right, and the newest released compiler helps to understand how it plays out. Every rule is tested against a real `readonly` field, in every supported version of C#.

### Structs inside the parameter are readonly too, but objects it refers to are not

Fields of a struct, and the elements of an inline array or a fixed-size buffer, are stored inside the parameter. So `p.Margins.Left = 1` is reported, no matter how deeply the structs are nested. What a class reference, a pointer, or a `ref` field leads to is stored somewhere else, so `p.Customer.Name = "Ada"` is allowed.

For a `ref`, `out`, `in` or `ref readonly` parameter, the reference itself is readonly, and not the contents that it refers to. A `readonly ref` field works the same way. So `p = ref other` is reported, but `p = 5` isn't.

### Any call that could change the parameter is reported, even one the compiler generates

A member of a struct could change it unless the member is `readonly`. The same is true for a member of a type parameter that might turn out to be a struct. It doesn't matter whether the call is visible in the code, so this includes `foreach`, `await`, patterns, spreads, `fixed`, and indexing with `^1` or `1..`. A call that always works on a copy, even for an ordinary field, can't change the parameter and isn't reported.

### A writable reference is reported where it is created, not where it is used

`ref var r = ref p`, `M(ref p)`, `Span<T> s = p` and `foreach (ref var x in p)` are reported even if nothing is ever written through the reference, because the compiler rejects them for a `readonly` field too. After that, the reference isn't followed, so a later `r = 5` isn't reported as well.

### Fixes protect the parameter, even if the code relied on changing it

After a fix, the code does what it would do with a `readonly` field. Each access gets its own fresh copy of the whole parameter, and losing a change to the parameter is never a reason to withhold a fix. A writable reference becomes a readonly one where that compiles, such as `ref readonly` or `ReadOnlySpan<T>`. A plain write such as `p = 5` has no fix, because a `readonly` field would reject it too.

A copy is never made with a cast. It's a pattern variable in any `bool` expression, otherwise a local in front of the statement, and otherwise a `switch` expression. If none of these compiles, as in an expression tree, there is no fix. Its name contains "Copy".

## A compiler that deviates from the specification only matters if the parameter could be changed

If a compiler deviates from the specification, or an older compiler from a newer one, the analyzer usually doesn't follow it. There is one exception: if this leaves a hole through which code could change the parameter without a report, the analyzer and its fixes play it safe for that compiler.

## Every difference from a `readonly` field is listed with its reason

| Difference | Reason |
| --- | --- |
| Copies, and the conversion of an inline array to `ReadOnlySpan<T>` before slicing it, have to be written explicitly. A `foreach` loop over a slice doesn't need the conversion. | The analyzer can't make them. |
| Members of enums, of the built-in types and of `DateTime` are never reported. | They can't change the value, but some frameworks don't declare them `readonly`. |
| A parameter can be passed with `ref` to a `ref readonly` parameter. | The other method can't change it either way. |
| `GetType()` is allowed on a type parameter. | No struct can override it, so it can't change the value. |
| Spreads, patterns with `when` or with a redundant part, and patterns in initializers are reported whenever they call a member that could change the parameter. | Whether the compiler copies, or makes the call at all, depends on details that a reader can't see. |
| A fix inside the argument of a method such as `Debug.Assert` changes the text that the method receives. | The copy has to be written there. The title of the fix says so. |

Anything else that differs is a bug.

## Every access is classified

Each use of a parameter is a read, a call that needs a copy, a write, or a writable reference. A use that the analyzer doesn't recognize makes a test fail. In a user's build it's allowed, so that nobody gets an error for correct code.

Recognizing a use isn't enough, because a new version of C# can give existing syntax a new meaning. For example, `p is int` calls a property if `p` is a union. So the tests also look at the compiled code, and fail if it could change the parameter without a report.

Both checks only see code that exists. That's why support for a new version of C# starts with snippets for each of its new features, and a test fails until that version has been looked at.

# Implementation principles

## Documentation is always correct

A change to a rule updates the readme, the comment on the attribute and this file in the same commit. Examples in the documentation run as tests.

## The repository contains only what helps to keep these principles

Accuracy comes first, then clarity, then length. Each rule is written down in one place. Tests may be long, but it has to be clear what each one checks and why it expects that result.

## Every supported SDK can use its latest version of C#, with as few builds as possible

The package works with every .NET SDK that Microsoft currently supports, and all principles apply to the latest released version of C# in each of them. Only this decides how many builds the package contains. The SDK picks the build, so the analyzer never checks the version of the compiler while it runs.

The code is the same in all builds wherever possible. Where it has to differ, it uses `#if` with a symbol such as `ROSLYN5_12_OR_GREATER`. If a compiler leaves a hole, the build that it loads closes it, even if other compilers load this build too. Tests compare how the builds behave with these compilers.
