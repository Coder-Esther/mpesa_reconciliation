-- Check the pattern tables, then report them.

create or replace temp view tests as
select
    *,
    round(1000.0 * items / chances, 2) as rate_per_1000,
    round(1000.0 * (pool_items - items) / nullif(pool_chances - chances, 0), 2) as rate_of_others
from pattern_tests;

-- Two of the measures join or rename exception types.
create or replace temp view measure_totals as
select measure, base, count(*) filter (happened) as items, sum(value_kes) filter (happened) as value_kes
from pattern_items group by all;

-- src/find_patterns.py stops with an error if any problem_count is not 0.
create or replace table pattern_checks as
select 'Measures that disagree with the exceptions table' as check_name, count(*) as problem_count
from measure_totals m
where m.measure not in ('Refund given', 'Sale voided')
  and m.items <> (
      select count(*) from exceptions e
      where e.exception_type = m.measure
         or (m.measure = 'Sale and payment amounts differ' and e.exception_type in ('Sale amount is more than the payment', 'Sale amount is less than the payment'))
  )
union all
select 'Refunds or voids that disagree with the clean tables',
    ((select items from measure_totals where measure = 'Refund given') <> (select count(*) from refunds))::int
    + ((select items from measure_totals where measure = 'Sale voided') <> (select count(*) from sales where is_voided))::int
union all
select 'Shop or hour groups that do not add up to the total', count(*)
from (
    select t.measure, t.compared_with
    from pattern_tests t join measure_totals m on m.measure = t.measure
    where t.dimension in ('shop', 'hour')
    group by t.measure, t.compared_with, m.items
    having sum(t.items) <> m.items
)
union all
select 'Groups that appear twice in one comparison',
    (select count(*) from pattern_tests) - (select count(*) from (select distinct measure, dimension, group_name, compared_with from pattern_tests));

-- title: Strong patterns
-- note: rate_per_1000 is items per 1,000 chances. expected_items is what the group would have if the problem struck at random. "Strong" means luck would almost never produce this many, even allowing for how many groups we tested. It does not say why it happened, and it is not proof of wrongdoing.
select measure, dimension, group_name, compared_with, items, chances, round(expected_items, 1) as expected_items, rate_per_1000, rate_of_others
from tests
where finding like 'Strong%'
order by measure, dimension, group_name, compared_with;

-- title: Person or shop? Cashiers compared twice
-- note: A cashier who stands out against everyone but not against colleagues works in a shop where the problem is general. A cashier who stands out both times is different from people doing the same job in the same place.
select
    a.measure, a.group_name as cashier, a.items, a.rate_per_1000,
    a.rate_of_others as rate_all_others, c.rate_of_others as rate_colleagues,
    split_part(a.finding, ':', 1) as against_everyone, split_part(c.finding, ':', 1) as against_colleagues
from tests a
join tests c on c.measure = a.measure and c.group_name = a.group_name and c.compared_with = 'colleagues in the same shop'
where a.compared_with = 'all other cashiers' and (a.finding <> 'Not unusual' or c.finding <> 'Not unusual')
order by a.measure, a.group_name;

-- title: Why counts mislead: voided sales
-- note: The five cashiers with the most voided sales. A high count can go with an ordinary rate.
select group_name as cashier, items as voided_sales, chances as mpesa_sales, rate_per_1000, rate_of_others, split_part(finding, ':', 1) as finding
from tests
where measure = 'Sale voided' and compared_with = 'all other cashiers'
order by items desc, group_name
limit 5;

-- title: Mombasa: unknown codes by time of day
-- note: The 17:00 split was chosen after seeing the data, so confirm it on new data before relying on it.
select
    if(hour >= 17, '17:00 to 21:00', '08:00 to 17:00') as time_of_day,
    count(*) as completed_mpesa_sales, count(*) filter (happened) as unknown_codes,
    count(*) filter (happened and cashier_id = 'C017') as by_c017,
    count(*) filter (happened and cashier_id = 'C018') as by_c018,
    count(*) filter (happened and cashier_id = 'C019') as by_c019,
    round(1000.0 * count(*) filter (happened) / count(*), 2) as rate_per_1000
from pattern_items
where measure = 'Code not on the statement' and branch_id = 'B05'
group by time_of_day
order by time_of_day;

-- title: Customers with repeated reversals
-- note: Every payment these customers made in the three months.
select
    customer_ref, any_value(branch_id) as branch_id, count(*) as payments, count(*) filter (happened) as reversed,
    round(100.0 * count(*) filter (happened) / count(*), 1) as percent_reversed,
    sum(value_kes) filter (happened) as reversed_kes,
    count(distinct cashier_id) filter (happened) as cashiers_who_served_them
from pattern_items
where measure = 'Payment reversed after a completed sale'
group by customer_ref
having count(*) filter (happened) >= 3
order by reversed desc;

-- title: C006: whose code was used again?
-- note: Reused codes at Thika, by the cashier who made the first sale.
select
    first_sale.cashier_id as first_sale_by, count(*) as codes_used_again,
    min(epoch(second_time.corrected_time) - epoch(first_time.corrected_time))::int // 60 as shortest_gap_minutes,
    max(epoch(second_time.corrected_time) - epoch(first_time.corrected_time))::int // 60 as longest_gap_minutes
from exceptions e
join matches m on m.transaction_code = e.transaction_code
join sales first_sale on first_sale.receipt_no = m.receipt_no
join sale_times first_time on first_time.receipt_no = m.receipt_no
join sale_times second_time on second_time.receipt_no = e.receipt_no
where e.exception_type = 'Code already used on another receipt'
group by first_sale.cashier_id
order by codes_used_again desc;

-- title: C010 and colleagues: refunds
select
    p.cashier_id, count(*) as completed_mpesa_sales, count(r.receipt_no) as refunds,
    count(e.reference) as broke_the_rules, count(r.receipt_no) - count(e.reference) as followed_the_rules,
    round(1000.0 * count(r.receipt_no) / count(*), 2) as refunds_per_1000
from pattern_items p
left join refunds r on r.receipt_no = p.item
left join exceptions e on e.reference = r.refund_no and e.exception_type = 'Refund broke the refund rules'
where p.measure = 'Refund given' and p.branch_id = 'B03'
group by p.cashier_id
order by p.cashier_id;

-- title: Are the items unusually large?
-- note: The value of each item, compared with everything in its base.
select
    measure, count(*) filter (happened) as items,
    min(value_kes) filter (happened) as smallest, median(value_kes) filter (happened)::decimal(12, 2) as middle_value,
    median(value_kes)::decimal(12, 2) as middle_value_of_base
from pattern_items
where measure in ('Code not on the statement', 'Code already used on another receipt', 'Payment reversed after a completed sale', 'Refund broke the refund rules', 'Possible double payment', 'M-Pesa code mistyped', 'M-Pesa code left blank')
group by measure
order by middle_value desc;

-- title: Problems that are spread out
-- note: No strong pattern by cashier, shop, customer or hour. This is what ordinary mistakes tend to look like, and it supports the "likely honest error" label.
select
    m.measure, m.items,
    (select if(count(cashier_id) = 0, 'not known', count(distinct cashier_id)::varchar) from pattern_items p where p.measure = m.measure and p.happened) as cashiers_involved,
    (select count(distinct branch_id) from pattern_items p where p.measure = m.measure and p.happened) as shops_involved,
    (select count(*) from tests t where t.measure = m.measure and t.finding like 'Weak%') as weak_signals
from measure_totals m
where not exists (select 1 from tests t where t.measure = m.measure and t.finding like 'Strong%')
order by m.items desc;

-- title: Weak signals
-- note: Fewer than 1 in 100 by luck when looked at alone, but not after allowing for the number of groups tested. Watch these. Do not act on them.
select measure, dimension, group_name, compared_with, items, round(expected_items, 1) as expected_items, rate_per_1000, rate_of_others
from tests
where finding like 'Weak%'
order by measure, dimension, group_name, compared_with;

-- title: How many groups were tested
select dimension, compared_with, count(*) as groups_tested, count(*) filter (finding like 'Strong%') as strong, count(*) filter (finding like 'Weak%') as weak
from tests
group by all
order by dimension, compared_with;

-- title: Safety checks
-- note: Every problem_count must be 0, or the script stops with an error.
select * from pattern_checks;
