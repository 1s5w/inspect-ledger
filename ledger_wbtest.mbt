///|
test "日期解析与格式化往返" {
  inspect(format_date(parse_date("2026-12-24").unwrap()), content="2026-12-24")
  inspect(format_date(parse_date("2024-02-29").unwrap()), content="2024-02-29")
  inspect(parse_date("2026-02-29") is None, content="true")
  inspect(parse_date("2026/12/24") is None, content="true")
  inspect(parse_date("2026-13-01") is None, content="true")
}

///|
test "设备登记与重复编号拒绝" {
  let ledger = empty_ledger()
  let device : Device = {
    id: "ZCJ-01",
    name: "转辙机",
    location: "站台端墙外",
    cycle_days: 30,
  }
  let ledger = add_device(ledger, device).unwrap()
  inspect(ledger.devices.length(), content="1")
  inspect(add_device(ledger, device) is Err(_), content="true")
  inspect(
    add_device(ledger, { ..device, id: "X-01", cycle_days: 0, }) is Err(_),
    content="true",
  )
}

///|
test "设备关键词查询" {
  let ledger = sample_ledger()
  inspect(search_devices(ledger, "").length(), content="4")
  inspect(search_devices(ledger, "机房").length(), content="3")
  inspect(search_devices(ledger, "UPS").length(), content="1")
  inspect(search_devices(ledger, "不存在").length(), content="0")
}

///|
test "巡检录入校验设备存在" {
  let ledger = sample_ledger()
  let ok = add_inspection(ledger, {
    device_id: "ZCJ-01",
    date: "2026-12-24",
    item: "表示杆缺口测量",
    result: "正常",
    inspector: "王工",
  })
  inspect(ok.unwrap().inspections.length(), content="4")
  let bad = add_inspection(ledger, {
    device_id: "NOPE",
    date: "2026-12-24",
    item: "检查",
    result: "正常",
    inspector: "王工",
  })
  inspect(bad is Err(_), content="true")
}

///|
test "到期提醒含逾期与从未巡检" {
  let ledger = sample_ledger()
  let items = due_devices(ledger, "2026-12-24", 7)
  // UPS-01 上次 2026-11-20 +30天 = 12-20，逾期4天
  // LS-01 从未巡检，立即到期
  // ZCJ-01 上次 12-01 +30天 = 12-31，7天内到期
  inspect(items.length(), content="3")
  inspect(items[0].device_id, content="UPS-01")
  inspect(items[0].overdue_days, content="4")
  inspect(items[0].next_date, content="2026-12-20")
}

///|
test "故障登记与关闭" {
  let ledger = sample_ledger()
  inspect(faults_by_status(ledger, "处理中").length(), content="1")
  let ledger = close_fault(ledger, "F-001", "2026-12-25").unwrap()
  inspect(faults_by_status(ledger, "已关闭").length(), content="1")
  inspect(ledger.faults[0].closed_date, content="2026-12-25")
  inspect(close_fault(ledger, "F-999", "2026-12-25") is Err(_), content="true")
}

///|
test "统计汇总" {
  let s = stats(sample_ledger())
  inspect(s.device_count, content="4")
  inspect(s.inspection_count, content="3")
  inspect(s.fault_count, content="1")
  inspect(s.open_fault_count, content="1")
  inspect(s.closed_fault_count, content="0")
  inspect(s.abnormal_inspection_count, content="0")
}

///|
test "JSON 序列化往返" {
  let ledger = sample_ledger()
  let text = ledger_to_json(ledger)
  let restored = ledger_from_json(text)
  inspect(restored == ledger, content="true")
}

///|
test "CSV 导出含表头与转义" {
  let ledger = sample_ledger()
  inspect(
    devices_csv(ledger).contains("编号,名称,位置,巡检周期(天)"),
    content="true",
  )
  inspect(inspections_csv(ledger).contains("ZCJ-01,2026-12-01"), content="true")
  inspect(faults_csv(ledger).contains("F-001,ZCJ-01"), content="true")
  let with_comma = add_device(empty_ledger(), {
    id: "A-01",
    name: "设备,甲",
    location: "机房\"东\"",
    cycle_days: 7,
  }).unwrap()
  inspect(devices_csv(with_comma).contains("\"设备,甲\""), content="true")
}
