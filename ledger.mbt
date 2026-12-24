///|
/// 设备巡检台账核心逻辑：纯函数实现，文件 IO 在 cmd/main 中完成。

///|
#derive(@json.ToJson, @json.FromJson, Eq, Debug)
pub(all) struct Device {
  id : String
  name : String
  location : String
  cycle_days : Int32
}

///|
#derive(@json.ToJson, @json.FromJson, Eq, Debug)
pub(all) struct Inspection {
  device_id : String
  date : String
  item : String
  result : String
  inspector : String
}

///|
#derive(@json.ToJson, @json.FromJson, Eq, Debug)
pub(all) struct Fault {
  id : String
  device_id : String
  date : String
  description : String
  status : String
  closed_date : String
}

///|
#derive(@json.ToJson, @json.FromJson, Eq, Debug)
pub(all) struct Ledger {
  devices : Array[Device]
  inspections : Array[Inspection]
  faults : Array[Fault]
}

///|
pub fn empty_ledger() -> Ledger {
  { devices: [], inspections: [], faults: [], }
}

///|
pub fn ledger_to_json(ledger : Ledger) -> String {
  @json.to_json(ledger).stringify(indent=2)
}

///|
pub fn ledger_from_json(text : String) -> Ledger raise {
  let value = @json.parse(text)
  @json.from_json(value)
}

///|
pub fn find_device(ledger : Ledger, id : String) -> Device? {
  for device in ledger.devices {
    if device.id == id {
      return Some(device)
    }
  }
  None
}

///|
pub fn add_device(ledger : Ledger, device : Device) -> Result[Ledger, String] {
  if device.id == "" {
    return Err("设备编号不能为空")
  }
  if device.cycle_days <= 0 {
    return Err("巡检周期必须为正整数天")
  }
  if find_device(ledger, device.id) is Some(_) {
    return Err("设备编号已存在: " + device.id)
  }
  let devices = ledger.devices.copy()
  devices.push(device)
  Ok({ ..ledger, devices, })
}

///|
pub fn search_devices(ledger : Ledger, keyword : String) -> Array[Device] {
  if keyword == "" {
    return ledger.devices.copy()
  }
  let result : Array[Device] = []
  for device in ledger.devices {
    if device.id.contains(keyword) ||
      device.name.contains(keyword) ||
      device.location.contains(keyword) {
      result.push(device)
    }
  }
  result
}

///|
pub fn add_inspection(
  ledger : Ledger,
  inspection : Inspection,
) -> Result[Ledger, String] {
  if find_device(ledger, inspection.device_id) is None {
    return Err("设备不存在: " + inspection.device_id)
  }
  if parse_date(inspection.date) is None {
    return Err("日期格式应为 YYYY-MM-DD: " + inspection.date)
  }
  let inspections = ledger.inspections.copy()
  inspections.push(inspection)
  Ok({ ..ledger, inspections, })
}

///|
pub fn inspections_of(ledger : Ledger, device_id : String) -> Array[Inspection] {
  let result : Array[Inspection] = []
  for inspection in ledger.inspections {
    if device_id == "" || inspection.device_id == device_id {
      result.push(inspection)
    }
  }
  result
}

///|
pub fn add_fault(ledger : Ledger, fault : Fault) -> Result[Ledger, String] {
  if find_device(ledger, fault.device_id) is None {
    return Err("设备不存在: " + fault.device_id)
  }
  if parse_date(fault.date) is None {
    return Err("日期格式应为 YYYY-MM-DD: " + fault.date)
  }
  for existing in ledger.faults {
    if existing.id == fault.id {
      return Err("故障编号已存在: " + fault.id)
    }
  }
  let faults = ledger.faults.copy()
  faults.push(fault)
  Ok({ ..ledger, faults, })
}

///|
pub fn close_fault(
  ledger : Ledger,
  fault_id : String,
  closed_date : String,
) -> Result[Ledger, String] {
  if parse_date(closed_date) is None {
    return Err("日期格式应为 YYYY-MM-DD: " + closed_date)
  }
  let faults : Array[Fault] = []
  let mut found = false
  for fault in ledger.faults {
    if fault.id == fault_id {
      found = true
      faults.push({ ..fault, status: "已关闭", closed_date, })
    } else {
      faults.push(fault)
    }
  }
  if !found {
    return Err("故障不存在: " + fault_id)
  }
  Ok({ ..ledger, faults, })
}

///|
pub fn faults_by_status(ledger : Ledger, status : String) -> Array[Fault] {
  let result : Array[Fault] = []
  for fault in ledger.faults {
    if status == "" || fault.status == status {
      result.push(fault)
    }
  }
  result
}

///|
/// 解析 YYYY-MM-DD 为自 1970-01-01 起的天数，格式不合法返回 None。
pub fn parse_date(text : String) -> Int32? {
  let parts : Array[String] = []
  let mut current = ""
  for ch in text {
    if ch == '-' {
      parts.push(current)
      current = ""
    } else {
      current = current + ch.to_string()
    }
  }
  parts.push(current)
  if parts.length() != 3 {
    return None
  }
  guard parse_non_negative_int(parts[0]) is Some(year) else { return None }
  guard parse_non_negative_int(parts[1]) is Some(month) else { return None }
  guard parse_non_negative_int(parts[2]) is Some(day) else { return None }
  if month < 1 || month > 12 || day < 1 || day > days_in_month(year, month) {
    return None
  }
  Some(days_from_civil(year, month, day))
}

///|
fn parse_non_negative_int(text : String) -> Int32? {
  if text == "" {
    return None
  }
  let mut value = 0
  for ch in text {
    let digit = ch.to_int() - '0'.to_int()
    if digit < 0 || digit > 9 {
      return None
    }
    value = value * 10 + digit
  }
  Some(value)
}

///|
fn is_leap_year(year : Int32) -> Bool {
  year % 4 == 0 && (year % 100 != 0 || year % 400 == 0)
}

///|
fn days_in_month(year : Int32, month : Int32) -> Int32 {
  match month {
    1 | 3 | 5 | 7 | 8 | 10 | 12 => 31
    4 | 6 | 9 | 11 => 30
    2 => if is_leap_year(year) { 29 } else { 28 }
    _ => 0
  }
}

///|
/// Howard Hinnant 的 days_from_civil 算法。
fn days_from_civil(year_in : Int32, month : Int32, day : Int32) -> Int32 {
  let year = if month <= 2 { year_in - 1 } else { year_in }
  let era = (if year >= 0 { year } else { year - 399 }) / 400
  let yoe = year - era * 400
  let mp = if month > 2 { month - 3 } else { month + 9 }
  let doy = (153 * mp + 2) / 5 + day - 1
  let doe = yoe * 365 + yoe / 4 - yoe / 100 + doy
  era * 146097 + doe - 719468
}

///|
/// 天数转回 YYYY-MM-DD。
pub fn format_date(days : Int32) -> String {
  let z = days + 719468
  let era = (if z >= 0 { z } else { z - 146096 }) / 146097
  let doe = z - era * 146097
  let yoe = (doe - doe / 1460 + doe / 36524 - doe / 146096) / 365
  let year_base = yoe + era * 400
  let doy = doe - (365 * yoe + yoe / 4 - yoe / 100)
  let mp = (5 * doy + 2) / 153
  let day = doy - (153 * mp + 2) / 5 + 1
  let month = if mp < 10 { mp + 3 } else { mp - 9 }
  let year = if month <= 2 { year_base + 1 } else { year_base }
  pad4(year) + "-" + pad2(month) + "-" + pad2(day)
}

///|
fn pad2(value : Int32) -> String {
  if value < 10 {
    "0" + value.to_string()
  } else {
    value.to_string()
  }
}

///|
fn pad4(value : Int32) -> String {
  let text = value.to_string()
  let mut result = text
  while result.length() < 4 {
    result = "0" + result
  }
  result
}

///|
#derive(Eq, Debug)
pub(all) struct DueItem {
  device_id : String
  device_name : String
  last_date : String
  next_date : String
  overdue_days : Int32
}

///|
/// 到期提醒：返回在 within_days 天内到期（含已逾期）的设备，按逾期天数降序。
/// 从未巡检的设备视为立即到期，last_date 为空、next_date 为 today。
pub fn due_devices(
  ledger : Ledger,
  today : String,
  within_days : Int32,
) -> Array[DueItem] {
  let today_days = match parse_date(today) {
    Some(days) => days
    None => return []
  }
  let result : Array[DueItem] = []
  for device in ledger.devices {
    let mut last_days : Int32? = None
    let mut last_date = ""
    for inspection in ledger.inspections {
      if inspection.device_id == device.id {
        match parse_date(inspection.date) {
          Some(days) =>
            match last_days {
              Some(current) =>
                if days > current {
                  last_days = Some(days)
                  last_date = inspection.date
                }
              None => {
                last_days = Some(days)
                last_date = inspection.date
              }
            }
          None => ()
        }
      }
    }
    let next_days = match last_days {
      Some(days) => days + device.cycle_days
      None => today_days
    }
    if next_days <= today_days + within_days {
      result.push({
        device_id: device.id,
        device_name: device.name,
        last_date,
        next_date: format_date(next_days),
        overdue_days: today_days - next_days,
      })
    }
  }
  result.sort_by(fn(a, b) { b.overdue_days.compare(a.overdue_days) })
  result
}

///|
#derive(Eq, Debug)
pub(all) struct Stats {
  device_count : Int32
  inspection_count : Int32
  fault_count : Int32
  open_fault_count : Int32
  closed_fault_count : Int32
  abnormal_inspection_count : Int32
}

///|
pub fn stats(ledger : Ledger) -> Stats {
  let mut open_faults = 0
  let mut closed_faults = 0
  for fault in ledger.faults {
    if fault.status == "已关闭" {
      closed_faults = closed_faults + 1
    } else {
      open_faults = open_faults + 1
    }
  }
  let mut abnormal = 0
  for inspection in ledger.inspections {
    if inspection.result != "正常" {
      abnormal = abnormal + 1
    }
  }
  {
    device_count: ledger.devices.length(),
    inspection_count: ledger.inspections.length(),
    fault_count: ledger.faults.length(),
    open_fault_count: open_faults,
    closed_fault_count: closed_faults,
    abnormal_inspection_count: abnormal,
  }
}

///|
fn csv_escape(text : String) -> String {
  if text.contains(",") || text.contains("\"") || text.contains("\n") {
    let mut escaped = ""
    for ch in text {
      if ch == '"' {
        escaped = escaped + "\"\""
      } else {
        escaped = escaped + ch.to_string()
      }
    }
    "\"" + escaped + "\""
  } else {
    text
  }
}

///|
fn csv_row(fields : Array[String]) -> String {
  let escaped : Array[String] = []
  for field in fields {
    escaped.push(csv_escape(field))
  }
  escaped.join(",")
}

///|
pub fn devices_csv(ledger : Ledger) -> String {
  let lines : Array[String] = ["编号,名称,位置,巡检周期(天)"]
  for device in ledger.devices {
    lines.push(
      csv_row([
        device.id,
        device.name,
        device.location,
        device.cycle_days.to_string(),
      ]),
    )
  }
  lines.join("\n") + "\n"
}

///|
pub fn inspections_csv(ledger : Ledger) -> String {
  let lines : Array[String] = [
    "设备编号,日期,巡检项目,结果,巡检人",
  ]
  for inspection in ledger.inspections {
    lines.push(
      csv_row([
        inspection.device_id,
        inspection.date,
        inspection.item,
        inspection.result,
        inspection.inspector,
      ]),
    )
  }
  lines.join("\n") + "\n"
}

///|
pub fn faults_csv(ledger : Ledger) -> String {
  let lines : Array[String] = [
    "故障编号,设备编号,日期,描述,状态,关闭日期",
  ]
  for fault in ledger.faults {
    lines.push(
      csv_row([
        fault.id,
        fault.device_id,
        fault.date,
        fault.description,
        fault.status,
        fault.closed_date,
      ]),
    )
  }
  lines.join("\n") + "\n"
}

///|
/// 示例数据：地铁通号设备场景。
pub fn sample_ledger() -> Ledger {
  {
    devices: [
      {
        id: "ZCJ-01",
        name: "转辙机",
        location: "站台端墙外",
        cycle_days: 30,
      },
      {
        id: "JAX-01",
        name: "计轴设备",
        location: "设备机房",
        cycle_days: 90,
      },
      {
        id: "UPS-01",
        name: "UPS电源",
        location: "设备机房",
        cycle_days: 30,
      },
      {
        id: "LS-01",
        name: "联锁机柜",
        location: "设备机房",
        cycle_days: 90,
      },
    ],
    inspections: [
      {
        device_id: "ZCJ-01",
        date: "2026-12-01",
        item: "开程与密贴检查",
        result: "正常",
        inspector: "张工",
      },
      {
        device_id: "UPS-01",
        date: "2026-11-20",
        item: "电池电压与告警检查",
        result: "正常",
        inspector: "李工",
      },
      {
        device_id: "JAX-01",
        date: "2026-12-10",
        item: "计轴状态确认",
        result: "正常",
        inspector: "张工",
      },
    ],
    faults: [
      {
        id: "F-001",
        device_id: "ZCJ-01",
        date: "2026-12-15",
        description: "表示杆缺口偏差",
        status: "处理中",
        closed_date: "",
      },
    ],
  }
}
