"""Read-only domain parity check for the V6 prototype and PostgreSQL."""
import argparse
import itertools

import psycopg

from registration_service import AcademicRepository, Ctx, LetterGradeScale, STATES, default_eligibility


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('dsn', help='Connection for an isolated, seeded V6 database')
    args = parser.parse_args()
    mismatches = []
    with psycopg.connect(args.dsn) as db:
        db.execute('SET TRANSACTION READ ONLY')
        db.execute("SET LOCAL app.as_of='2026-12-12'")
        repo = AcademicRepository(db)
        rules, scale = default_eligibility(), LetterGradeScale()
        pairs = list(itertools.product(repo.student, repo.section))
        for student, section in pairs:
            actual = sorted(rules.check(Ctx(student, section, repo, scale)))
            expected = sorted(row[0] for row in db.execute(
                'SELECT code FROM fn_check_eligibility(%s,%s)', (student,section)))
            if actual != expected:
                mismatches.append((student,section,actual,expected))
        transitions = list(itertools.product(STATES,repeat=2))
        for source,target in transitions:
            expected = db.execute('SELECT fn_registration_transition_allowed(%s,%s)',(source,target)).fetchone()[0]
            actual = STATES[source].can_move_to(target)
            if actual != expected:
                mismatches.append((source,target,actual,expected))
    for mismatch in mismatches:
        print('MISMATCH',mismatch)
    print(f'{len(pairs)} eligibility pairs, {len(transitions)} status pairs, {len(mismatches)} mismatches')
    return int(bool(mismatches))


if __name__ == '__main__':
    raise SystemExit(main())
