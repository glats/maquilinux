# Fixture: a document that cites a path that does not exist

This fixture exists so `tests/porting-doc.bats` can prove that the
documentation path lint really bites. It cites a path that is not in the
repository:

`docs/agents/nope-porting-target.md`

`mql lint docs` must report it as a `DOC-PATH` violation and exit non-zero.
Nothing in this fixture may be cited by a real document.
