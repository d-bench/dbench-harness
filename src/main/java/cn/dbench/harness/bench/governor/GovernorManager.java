/*
 * Copyright 2026 dbench-harness Contributors
 *
 * Licensed under the Apache License, Version 2.0 (the "License");
 * you may not use this file except in compliance with the License.
 * You may obtain a copy of the License at
 *
 *     http://www.apache.org/licenses/LICENSE-2.0
 *
 * Unless required by applicable law or agreed to in writing, software
 * distributed under the License is distributed on an "AS IS" BASIS,
 * WITHOUT WARRANTIES OR CONDITIONS OF ANY KIND, either express or implied.
 * See the License for the specific language governing permissions and
 * limitations under the License.
 */

package cn.dbench.harness.bench.governor;

import java.util.ArrayList;
import java.util.List;

import cn.dbench.harness.control.experiment.GovernorConfig;
import cn.dbench.harness.bench.spi.LoadGovernor;

public final class GovernorManager {
  private final List<LoadGovernor> governors = new ArrayList<LoadGovernor>();

  public void configure(GovernorConfig config) {
    configure(config, "tpcc");
  }

  public void configure(GovernorConfig config, String driverType) {
    stopAll();
    governors.clear();
    if (config == null || !config.isEnabled()) {
      cn.dbench.harness.bench.tpcc.TpccRuntime.setRateLimited(false);
      return;
    }
    String type = driverType != null ? driverType.trim().toLowerCase() : "tpcc";
    boolean sysbench = "sysbench".equals(type);
    boolean tsbs = "tsbs".equals(type);
    if (config.getTargetTps() > 0) {
      if (sysbench) {
        governors.add(new SysbenchRateGovernor(config));
      } else if (tsbs) {
        governors.add(new TsbsRateGovernor(config));
      } else {
        governors.add(new TargetRateGovernor(config));
      }
    }
    // TPC-C NOPM/tpmC cap only when explicitly configured (>0). Stress tests use
    // governor.enabled=false and must not apply the fair-use 12.86 limit.
    if (!sysbench && !tsbs && config.getNopmLimitPerWarehouse() > 0) {
      governors.add(new TpccNopmGovernor(config));
    }
    boolean rateLimited = !governors.isEmpty();
    cn.dbench.harness.bench.tpcc.TpccRuntime.setRateLimited(rateLimited);
  }

  public void startAll() {
    for (LoadGovernor governor : governors) {
      governor.start();
    }
  }

  public void stopAll() {
    for (LoadGovernor governor : governors) {
      governor.stop();
    }
  }
}
