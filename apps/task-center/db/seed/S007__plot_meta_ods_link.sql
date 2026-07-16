-- Purpose: mirror soft ods_plot_id into tc.plot.meta (readable in task UI later).
-- Module: apps.task-center.db
-- Public: S007__plot_meta_ods_link
--
-- Reads agri_meta.plot_link if present; no hard dependency failure if empty.
-- Re-run after updating plot_link: delete seed ledger row for S007 then re-apply,
-- or UPDATE tc.plot.meta manually.

UPDATE tc.plot p
SET meta = COALESCE(p.meta, '{}'::jsonb)
  || jsonb_build_object(
    'ods_plot_id', l.ods_plot_id,
    'plot_link_status', l.status,
    'plot_link_note', l.note
  )
FROM agri_meta.plot_link l
WHERE l.tc_plot_id = p.id
  AND l.status IN ('active', 'provisional');
