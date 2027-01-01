:- include(start).

% Assets a to l own actions named after them: asset a owns a1 to a5.
has_action(a, a1).
has_action(a, a2).
has_action(a, a3).
has_action(a, a4).
has_action(a, a5).
has_action(b, b1).
has_action(b, b2).
has_action(b, b3).
has_action(c, c1).
has_action(d, d1).
has_action(e, e1).
has_action(e, e2).
has_action(f, f1).
has_action(g, g1).
has_action(g, g2).
has_action(h, h1).
has_action(h, h2).
has_action(i, i1).
has_action(i, i2).
has_action(j, j1).
has_action(k, k1).
has_action(l, l1).
has_action(l, l2).

% Actions that wait for an action of their own asset: a2 waits for a1.
has_precondition(a2, a1).
has_precondition(a3, a2).
has_precondition(a4, a3).
has_precondition(a5, a4).
has_precondition(b2, b1).
has_precondition(b3, b2).
has_precondition(e2, e1).
has_precondition(g2, g1).
has_precondition(h2, h1).
has_precondition(i2, i1).
has_precondition(l2, l1).

% Actions that wait for an action of another asset: b3 observes, a3 is its subject.
has_precondition(b3, a3).
has_precondition(d1, c1).
has_precondition(e1, d1).
has_precondition(e2, d1).
has_precondition(f1, e1).
has_precondition(f1, e2).
has_precondition(g2, h1).
has_precondition(h2, g1).
has_precondition(k1, l2).

% Each test lists every action, or asset, of the class.
:- begin_tests(classification).

test(default, set(X == [i1])) :- has_action(_, X), default(X).
test(default_singleton, set(X == [j1])) :- has_action(_, X), default_singleton(X).
test(default_terminal, set(X == [i2])) :- has_action(_, X), default_terminal(X).

test(default_observer, set(X == [b3, d1, e2, f1, g2, h2, k1])) :- has_action(_, X), default_observer(X).
test(terminal_observer, set(X == [b3, e2, g2, h2])) :- has_action(_, X), terminal_observer(X).
test(terminal_constrained_observer, set(X == [b3, g2, h2])) :- has_action(_, X), terminal_constrained_observer(X).
test(observer_precondition, set(X == [b1, b2, e1, g1, h1])) :- has_action(_, X), observer_precondition(X).

test(leading_subject, set(X == [c1, d1, e1, e2, l2])) :- has_action(_, X), leading_subject(X).
test(singleton_subject, set(X == [c1, d1])) :- has_action(_, X), singleton_subject(X).
test(terminal_subject, set(X == [e2, l2])) :- has_action(_, X), terminal_subject(X).
test(constrained_subject, set(X == [a3, e1, g1, h1])) :- has_action(_, X), constrained_subject(X).
test(subject_precondition, set(X == [a1, a2, e1, l1])) :- has_action(_, X), subject_precondition(X).
test(subject_constraint, set(X == [a4, a5, e2, g2, h2])) :- has_action(_, X), subject_constraint(X).
test(terminal_subject_constraint, set(X == [a5, e2, g2, h2])) :- has_action(_, X), terminal_subject_constraint(X).

test(observer_and_subject, set(X == [d1, e1, e2])) :- has_action(_, X), observer_and_subject(X).
test(observer_and_singleton_subject, set(X == [d1])) :- has_action(_, X), observer_and_singleton_subject(X).
test(observer_and_terminal_subject, set(X == [e2])) :- has_action(_, X), observer_and_terminal_subject(X).
test(observer_and_constrained_subject, set(X == [e1])) :- has_action(_, X), observer_and_constrained_subject(X).

test(primary_asset, set(A == [b, f, g, h, k])) :- has_action(A, _), primary_asset(A).

:- end_tests(classification).
