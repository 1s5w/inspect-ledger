///|
fn usage() -> String {
  "inspect-ledger 设备巡检台账 CLI\n" +
  "用法: inspect-ledger [--db 台账文件] <命令> [参数]\n" +
  "命令:\n" +
  "  seed                                  写入示例数据\n" +
  "  add-device 编号 名称 位置 周期天数    登记设备\n" +
  "  list-devices [关键词]                 查询设备\n" +
  "  inspect 设备编号 日期 项目 结果 巡检人  录入巡检记录\n" +
  "  list-inspections [设备编号]           查询巡检记录\n" +
  "  due 日期 [天数]                       到期提醒（默认7天内）\n" +
  "  add-fault 编号 设备编号 日期 描述     登记故障\n" +
  "  list-faults [状态]                    查询故障台账\n" +
  "  close-fault 编号 日期                 关闭故障\n" +
  "  stats                                 统计汇总\n" +
  "  export-csv devices|inspections|faults 导出CSV到标准输出\n" +
  "  export-json                           导出JSON到标准输出\n"
}

///|
fn parse_int_or(text : String, fallback : Int32) -> Int32 {
  let mut value = 0
  let mut ok = text.length() > 0
  for ch in text {
    let digit = ch.to_int() - '0'.to_int()
    if digit < 0 || digit > 9 {
      ok = false
    } else {
      value = value * 10 + digit
    }
  }
  if ok {
    value
  } else {
    fallback
  }
}

///|
async fn load_ledger(db_path : String) -> @ledger.Ledger {
  if @fs.exists(db_path) {
    let text = @fs.read_text(db_path)
    if text == "" {
      return @ledger.empty_ledger()
    }
    @ledger.ledger_from_json(text) catch {
      _ => {
        println("台账文件解析失败，按空台账处理: " + db_path)
        @ledger.empty_ledger()
      }
    }
  } else {
    @ledger.empty_ledger()
  }
}

///|
async fn save_ledger(db_path : String, ledger : @ledger.Ledger) -> Unit {
  @fs.write_text(db_path, @ledger.ledger_to_json(ledger) + "\n")
}

///|
async fn apply_result(
  db_path : String,
  result : Result[@ledger.Ledger, String],
  success_message : String,
) -> Unit {
  match result {
    Ok(ledger) => {
      save_ledger(db_path, ledger)
      println(success_message)
    }
    Err(message) => println("错误: " + message)
  }
}

///|
async fn main {
  let args = @env.args()
  let mut db_path = "ledger.json"
  let mut index = 1
  if args.length() > 2 && args[1] == "--db" {
    db_path = args[2]
    index = 3
  }
  if index >= args.length() {
    println(usage())
    return
  }
  let command = args[index]
  let rest : Array[String] = []
  let mut i = index + 1
  while i < args.length() {
    rest.push(args[i])
    i = i + 1
  }
  let ledger = load_ledger(db_path)
  match command {
    "seed" => {
      save_ledger(db_path, @ledger.sample_ledger())
      println("示例数据已写入 " + db_path)
    }
    "add-device" =>
      if rest.length() < 4 {
        println("用法: add-device 编号 名称 位置 周期天数")
      } else {
        apply_result(
          db_path,
          @ledger.add_device(ledger, {
            id: rest[0],
            name: rest[1],
            location: rest[2],
            cycle_days: parse_int_or(rest[3], 0),
          }),
          "设备已登记: " + rest[0],
        )
      }
    "list-devices" => {
      let keyword = if rest.length() > 0 { rest[0] } else { "" }
      let devices = @ledger.search_devices(ledger, keyword)
      println("编号\t名称\t位置\t巡检周期(天)")
      for device in devices {
        println(
          device.id +
          "\t" +
          device.name +
          "\t" +
          device.location +
          "\t" +
          device.cycle_days.to_string(),
        )
      }
      println("共 " + devices.length().to_string() + " 台设备")
    }
    "inspect" =>
      if rest.length() < 5 {
        println("用法: inspect 设备编号 日期 项目 结果 巡检人")
      } else {
        apply_result(
          db_path,
          @ledger.add_inspection(ledger, {
            device_id: rest[0],
            date: rest[1],
            item: rest[2],
            result: rest[3],
            inspector: rest[4],
          }),
          "巡检记录已录入: " + rest[0] + " " + rest[1],
        )
      }
    "list-inspections" => {
      let device_id = if rest.length() > 0 { rest[0] } else { "" }
      let inspections = @ledger.inspections_of(ledger, device_id)
      println("设备编号\t日期\t巡检项目\t结果\t巡检人")
      for inspection in inspections {
        println(
          inspection.device_id +
          "\t" +
          inspection.date +
          "\t" +
          inspection.item +
          "\t" +
          inspection.result +
          "\t" +
          inspection.inspector,
        )
      }
      println("共 " + inspections.length().to_string() + " 条巡检记录")
    }
    "due" =>
      if rest.length() < 1 {
        println("用法: due 日期 [天数]")
      } else {
        let within = if rest.length() > 1 {
          parse_int_or(rest[1], 7)
        } else {
          7
        }
        let items = @ledger.due_devices(ledger, rest[0], within)
        println(
          "设备编号\t名称\t上次巡检\t下次到期\t逾期天数",
        )
        for item in items {
          println(
            item.device_id +
            "\t" +
            item.device_name +
            "\t" +
            item.last_date +
            "\t" +
            item.next_date +
            "\t" +
            item.overdue_days.to_string(),
          )
        }
        println("共 " + items.length().to_string() + " 台设备到期/临期")
      }
    "add-fault" =>
      if rest.length() < 4 {
        println("用法: add-fault 编号 设备编号 日期 描述")
      } else {
        apply_result(
          db_path,
          @ledger.add_fault(ledger, {
            id: rest[0],
            device_id: rest[1],
            date: rest[2],
            description: rest[3],
            status: "处理中",
            closed_date: "",
          }),
          "故障已登记: " + rest[0],
        )
      }
    "list-faults" => {
      let status = if rest.length() > 0 { rest[0] } else { "" }
      let faults = @ledger.faults_by_status(ledger, status)
      println(
        "故障编号\t设备编号\t日期\t描述\t状态\t关闭日期",
      )
      for fault in faults {
        println(
          fault.id +
          "\t" +
          fault.device_id +
          "\t" +
          fault.date +
          "\t" +
          fault.description +
          "\t" +
          fault.status +
          "\t" +
          fault.closed_date,
        )
      }
      println("共 " + faults.length().to_string() + " 条故障记录")
    }
    "close-fault" =>
      if rest.length() < 2 {
        println("用法: close-fault 编号 日期")
      } else {
        apply_result(
          db_path,
          @ledger.close_fault(ledger, rest[0], rest[1]),
          "故障已关闭: " + rest[0],
        )
      }
    "stats" => {
      let s = @ledger.stats(ledger)
      println("设备总数: " + s.device_count.to_string())
      println("巡检记录: " + s.inspection_count.to_string())
      println("异常巡检: " + s.abnormal_inspection_count.to_string())
      println("故障总数: " + s.fault_count.to_string())
      println("未关闭故障: " + s.open_fault_count.to_string())
      println("已关闭故障: " + s.closed_fault_count.to_string())
    }
    "export-csv" =>
      if rest.length() < 1 {
        println("用法: export-csv devices|inspections|faults")
      } else {
        match rest[0] {
          "devices" => println(@ledger.devices_csv(ledger))
          "inspections" => println(@ledger.inspections_csv(ledger))
          "faults" => println(@ledger.faults_csv(ledger))
          _ => println("未知导出类型: " + rest[0])
        }
      }
    "export-json" => println(@ledger.ledger_to_json(ledger))
    _ => {
      println("未知命令: " + command)
      println(usage())
    }
  }
}
