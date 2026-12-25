///|
/// A scheduled job node inside a `ScheduleDag` with runtime duration and upstream dependencies.
#derive(Eq, Debug)
pub(all) struct JobNode {
  name : String
  expr : CronExpr
  duration_seconds : Int64
  depends_on : Array[String]
}

///|
/// Ordering warning emitted when a downstream job triggers before its upstream dependency
/// has finished executing.
#derive(Eq, Debug)
pub(all) struct DependencyWarning {
  upstream : String
  downstream : String
  upstream_finish : DateTime
  downstream_start : DateTime
  message : String
}

///|
pub impl Show for DependencyWarning with fn output(self, logger) {
  logger.write_string(self.message)
}

///|
/// Directed Acyclic Graph (DAG) of Cron-scheduled jobs for topological validation
/// and upstream/downstream schedule ordering audits.
pub struct ScheduleDag {
  nodes : Array[JobNode]
}

///|
/// Creates an empty `ScheduleDag`.
pub fn ScheduleDag::new() -> ScheduleDag {
  { nodes: [], }
}

///|
/// Adds a job node to the DAG. Returns `Err(DuplicateJob)` if `name` already exists.
pub fn ScheduleDag::add_job(
  self : ScheduleDag,
  name : String,
  cron_expr : String,
  duration_seconds~ : Int64 = 60L,
  depends_on~ : Array[String] = [],
) -> Result[Unit, CronError] {
  for n in self.nodes {
    if n.name == name {
      return Err(DuplicateJob(name))
    }
  }
  match parse(cron_expr) {
    Ok(expr) => {
      self.nodes.push({ name, expr, duration_seconds, depends_on, })
      Ok(())
    }
    Err(e) => Err(e)
  }
}

///|
fn ScheduleDag::find_index(self : ScheduleDag, name : String) -> Int32 {
  for i = 0; i < self.nodes.length(); i = i + 1 {
    if self.nodes[i].name == name {
      return i
    }
  }
  -1
}

///|
/// Computes a topological execution order using Kahn's algorithm.
/// Returns `Err` if a referenced dependency is missing or if a dependency cycle exists.
pub fn ScheduleDag::topological_order(
  self : ScheduleDag,
) -> Result[Array[String], CronError] {
  let n = self.nodes.length()
  let indegree = Array::make(n, 0)
  let adj : Array[Array[Int32]] = []
  for i = 0; i < n; i = i + 1 {
    adj.push([])
  }
  for i = 0; i < n; i = i + 1 {
    for dep in self.nodes[i].depends_on {
      let dep_idx = self.find_index(dep)
      if dep_idx < 0 {
        return Err(
          InvalidFieldValue(
            "dag",
            "job '\{self.nodes[i].name}' depends on unknown job '\{dep}'",
          ),
        )
      }
      adj[dep_idx].push(i)
      indegree[i] += 1
    }
  }
  let queue : Array[Int32] = []
  for i = 0; i < n; i = i + 1 {
    if indegree[i] == 0 {
      queue.push(i)
    }
  }
  let order : Array[String] = []
  let mut head = 0
  while head < queue.length() {
    let u = queue[head]
    head += 1
    order.push(self.nodes[u].name)
    for v in adj[u] {
      indegree[v] -= 1
      if indegree[v] == 0 {
        queue.push(v)
      }
    }
  }
  if order.length() != n {
    return Err(
      InvalidFieldValue("dag", "dependency cycle detected in ScheduleDag"),
    )
  }
  Ok(order)
}

///|
/// Audits upstream/downstream schedules over `[start, end]`.
/// Emits a `DependencyWarning` whenever a downstream job starts while its most recent
/// upstream run has not yet finished (or before the upstream's first run in the window).
pub fn ScheduleDag::audit_ordering(
  self : ScheduleDag,
  start : DateTime,
  end : DateTime,
  limit~ : Int32 = 1000,
) -> Array[DependencyWarning] {
  let warnings : Array[DependencyWarning] = []
  for node in self.nodes {
    let down_runs = node.expr.between(start, end, limit~)
    for dep_name in node.depends_on {
      let up_idx = self.find_index(dep_name)
      if up_idx < 0 {
        continue
      }
      let up_node = self.nodes[up_idx]
      let up_runs = up_node.expr.between(start, end, limit~)
      if up_runs.length() == 0 {
        continue
      }
      for d_start in down_runs {
        // Find latest upstream run <= d_start (or first upstream run if none before)
        let mut latest_up : DateTime? = None
        for u_start in up_runs {
          if u_start <= d_start {
            latest_up = Some(u_start)
          } else {
            break
          }
        }
        match latest_up {
          Some(u_start) => {
            let u_finish = match u_start.add_seconds(up_node.duration_seconds) {
              Ok(dt) => dt
              Err(_) => u_start
            }
            if d_start < u_finish {
              warnings.push({
                upstream: up_node.name,
                downstream: node.name,
                upstream_finish: u_finish,
                downstream_start: d_start,
                message: "downstream '\{node.name}' starts at \{d_start} before upstream '\{up_node.name}' finishes at \{u_finish}",
              })
            }
          }
          None => ()
        }
      }
    }
  }
  warnings
}
