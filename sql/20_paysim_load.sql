-- PART B: PAYSIM
-- PaySim is a separate simulated dataset. It has its own database file and is
-- never joined to, mixed with or compared with the shop data in Part A.

-- One step is one hour. The file is in step order, but the order of rows inside
-- a step means nothing, so we never treat a row as "earlier" within its own step.
create or replace table paysim as
select
    row_number() over ()::integer as row_id,
    step::integer as step,
    ((step - 1) // 24 + 1)::integer as day,
    ((step - 1) % 24)::integer as hour,
    type,
    amount::decimal(14, 2) as amount,
    nameOrig as sender,
    nameDest as receiver,
    oldbalanceOrg::decimal(16, 2) as sender_old_balance,
    newbalanceOrig::decimal(16, 2) as sender_new_balance,
    oldbalanceDest::decimal(16, 2) as receiver_old_balance,
    newbalanceDest::decimal(16, 2) as receiver_new_balance,
    isFraud = 1 as is_fraud,
    isFlaggedFraud = 1 as is_flagged_fraud
from read_csv(
    'data/raw/paysim/PS_20174392719_1491204439457_log.csv', header = true, parallel = false,
    types = {'amount': 'DECIMAL(14,2)', 'oldbalanceOrg': 'DECIMAL(16,2)', 'newbalanceOrig': 'DECIMAL(16,2)', 'oldbalanceDest': 'DECIMAL(16,2)', 'newbalanceDest': 'DECIMAL(16,2)'}
);

-- A random 10% of rows, for exploring only. It keeps fraud at its natural rate,
-- because every row has the same chance of being picked. hash() gives the same
-- sample every time. It is never used to train or test a model.
create or replace table paysim_sample as
select * from paysim where hash(row_id) % 10 = 0;
