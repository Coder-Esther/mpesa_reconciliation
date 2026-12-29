-- Score the exceptions table against the answer key.
--
--   precision  of the items we flagged, how many are in the key?
--   recall     of the items in the key, how many did we flag?
--
-- An item counts as correct only if both the problem type and the receipt or
-- payment agree. Finding the right receipt but calling it the wrong problem
-- counts as one miss and one false flag.

create or replace temp table key_rows as
select * from read_csv('data/answer_key/planted_problems.csv', header = true, all_varchar = true);

-- How the key's names line up with ours, and what identifies an item.
create or replace temp table type_map as
select * from (values
    ('Code not on statement', 'receipt', ['Code not on the statement']),
    ('Code reused on another sale', 'receipt', ['Code already used on another receipt']),
    ('Payment reversed after sale', 'receipt', ['Payment reversed after a completed sale']),
    ('Refund sent to a different customer', 'receipt', ['Refund broke the refund rules']),
    ('Withdrawal never reached the bank', 'payment', ['Withdrawal not received by the bank']),
    ('Bank received less than withdrawn', 'payment', ['Bank received less than was withdrawn']),
    ('Code typed wrongly', 'receipt', ['M-Pesa code mistyped', 'M-Pesa code typed in lowercase']),
    ('Code left blank', 'receipt', ['M-Pesa code left blank']),
    ('Customer underpaid', 'receipt', ['Sale amount is more than the payment']),
    ('Customer overpaid', 'receipt', ['Sale amount is less than the payment']),
    ('Paid to another branch till', 'receipt', ['Paid into another shop''s till']),
    ('Sale voided but payment kept', 'receipt', ['Payment for a voided sale']),
    ('Customer paid twice', 'payment', ['Possible double payment']),
    ('M-Pesa sale recorded as cash', 'payment', ['M-Pesa sale recorded as cash']),
    ('Payment with no sale recorded', 'payment', ['Payment with no sale recorded']),
    ('Statement row exported twice', 'payment', ['Statement row exported twice']),
    ('Shop clock one hour slow', 'shop and day', ['Shop clock wrong'])
) as v(problem, identified_by, our_types);

-- The key writes some references as "R000986 (code from R000885)", so take the
-- first receipt or the first payment code. It lists the slow clock as one row for
-- 10 to 16 November. We flag each day, so that row becomes seven.
create or replace temp table planted as
select k.problem, k.kind, k.explanation, k.kes_value::decimal(12, 2) as kes_value,
    if(m.identified_by = 'receipt', regexp_extract(k.reference, 'R[0-9]{6}'), regexp_extract(k.reference, 'T[A-Z0-9]{9}')) as item
from key_rows k
join type_map m on m.problem = k.problem
where m.identified_by <> 'shop and day'
union all
select k.problem, k.kind, k.explanation, 0, 'B04 ' || (date '2025-11-10' + d.i::int)::varchar
from key_rows k
cross join range(7) as d(i)
where k.problem = 'Shop clock one hour slow' and k.reference = 'B04, 10-16 Nov 2025';

create or replace temp table flagged as
select m.problem, e.exception_id, e.group_name, e.value_kes,
    case m.identified_by when 'receipt' then e.receipt_no when 'payment' then e.transaction_code else e.reference end as item
from exceptions e
join type_map m on list_contains(m.our_types, e.exception_type);

create or replace table key_scores as
with compared as (
    select coalesce(p.problem, f.problem) as problem, p.item is not null as planted_here, f.item is not null as flagged_here
    from planted p
    full join flagged f on f.problem = p.problem and f.item = p.item
)
select
    problem,
    count(*) filter (planted_here) as in_key,
    count(*) filter (flagged_here) as flagged,
    count(*) filter (planted_here and flagged_here) as correct,
    count(*) filter (planted_here and not flagged_here) as missed,
    count(*) filter (flagged_here and not planted_here) as wrongly_flagged,
    round(100.0 * correct / nullif(flagged, 0), 1) as precision_percent,
    round(100.0 * correct / in_key, 1) as recall_percent
from compared
group by problem;
