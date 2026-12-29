-- Report the answer key scores, before and after the fix.

create or replace temp table scores_before as
select * from read_csv('reports/08_scores_before.csv', header = true);

-- src/score_answer_key.py stops with an error if any problem_count is not 0.
create or replace table score_checks as
select 'Problem types in the key that we do not score' as check_name, count(*) as problem_count
from (select distinct problem from key_rows) where problem not in (select problem from type_map)
union all
select 'Key rows whose reference could not be read', count(*)
from planted where coalesce(item, '') = ''
union all
select 'Key rows lost or repeated (the clock row becomes 7)',
    abs((select count(*) from planted) - (select count(*) + 6 from key_rows))
    + (select count(*) from planted) - (select count(*) from (select distinct problem, item from planted))
union all
select 'Correct items whose KES value differs from the key', count(*)
from planted p
join flagged f on f.problem = p.problem and f.item = p.item
where p.kes_value <> 0 and p.kes_value <> f.value_kes;

-- title: Overall, before and after
-- note: precision is how many of our flags were right. recall is how many planted problems we found. "Before" was saved before anything was changed. These scores are for simulated data, where each problem was planted cleanly and the rules were written on the same data. Real M-Pesa data would score lower.
select 'Before' as version, sum(in_key)::int as in_key, sum(flagged)::int as flagged, sum(correct)::int as correct, sum(missed)::int as missed, sum(wrongly_flagged)::int as wrongly_flagged,
    round(100.0 * sum(correct) / sum(flagged), 1) as precision_percent, round(100.0 * sum(correct) / sum(in_key), 1) as recall_percent
from scores_before
union all
select 'After', sum(in_key), sum(flagged), sum(correct), sum(missed), sum(wrongly_flagged),
    round(100.0 * sum(correct) / sum(flagged), 1), round(100.0 * sum(correct) / sum(in_key), 1)
from key_scores;

-- title: By problem type
-- note: Weakest first. A slow clock is counted once per day.
select
    a.problem, a.in_key,
    b.correct as found_before, a.correct as found_after,
    b.wrongly_flagged as wrongly_flagged_before, a.wrongly_flagged as wrongly_flagged_after,
    b.precision_percent as precision_before, a.precision_percent as precision_after,
    b.recall_percent as recall_before, a.recall_percent as recall_after
from key_scores a
join scores_before b on b.problem = a.problem
order by recall_before, a.problem;

-- title: Still missed after the fix
-- note: Not fixed on purpose. Both receipts fit the payment, so the data does not show which one was paid. The pair is on the review list as one exception. Picking the answer because we have now seen the key would be fitting to the key.
select p.problem, p.item as receipt_no, p.kes_value, e.exception_type as how_we_reported_it, e.evidence
from planted p
left join flagged f on f.problem = p.problem and f.item = p.item
left join exceptions e on e.evidence like '%' || p.item || '%'
where f.item is null;

-- title: Did we call things by the right group?
-- note: The key has two groups of planted problems. The rows show where we placed the ones we found, after the fix. Before it, the 40 repeated statement rows were under Normal event.
select p.kind as group_in_key, f.group_name as our_group, count(*) as items
from planted p
join flagged f on f.problem = p.problem and f.item = p.item
group by all
order by group_in_key;

-- title: Did repaired and blank codes go to the right payment?
-- note: The key gives the correct code for each of these sales, so this tests the matching itself.
select p.problem, m.method, count(*) as sales, count(*) filter (contains(p.explanation, m.transaction_code)) as right_payment
from planted p
join matches m on m.receipt_no = p.item
where p.problem in ('Code typed wrongly', 'Code left blank')
group by all
order by p.problem, m.method;

-- title: Did we raise false alarms on normal events?
-- note: The key says these are normal and should not be reported as problems. in_key comes from the notes that came with the key.
select 'One payment for two receipts' as normal_event, 40 as in_key, (select count(*) from exceptions where exception_type = 'One payment for two receipts' and group_name = 'Normal event') as we_called_normal
union all
select 'Delayed confirmation', 60, (select count(*) from exceptions where exception_type = 'Payment confirmation delayed' and group_name = 'Normal event')
union all
select 'Ordinary voided sale', 70, (select count(*) from exceptions where exception_type = 'Voided sale with no payment' and group_name = 'Normal event')
union all
select 'Ordinary refund', 130, (select count(*) from refunds where refund_no not in (select reference from exceptions));

-- title: Safety checks
-- note: Every problem_count must be 0, or the script stops with an error.
select * from score_checks;
