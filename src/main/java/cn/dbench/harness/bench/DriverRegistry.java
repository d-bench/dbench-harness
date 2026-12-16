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

package cn.dbench.harness.bench;

import java.util.HashMap;
import java.util.Map;

import cn.dbench.harness.bench.jmeter.JMeterLoadDriver;
import cn.dbench.harness.bench.jmeter.JMeterScenes;
import cn.dbench.harness.bench.spi.LoadDriver;
import cn.dbench.harness.bench.sysbench.SysbenchLoadDriver;
import cn.dbench.harness.bench.tsbs.TsbsLoadDriver;
import cn.dbench.harness.bench.tpcc.TpccLoadDriver;

public final class DriverRegistry {
  private static final Map<String, LoadDriver> DRIVERS = new HashMap<String, LoadDriver>();

  static {
    register(new TpccLoadDriver());
    register(new SysbenchLoadDriver());
    register(new TsbsLoadDriver());
    for (String scene : JMeterScenes.all()) {
      register(new JMeterLoadDriver(scene));
    }
  }

  private DriverRegistry() {}

  public static void register(LoadDriver driver) {
    DRIVERS.put(driver.id().toLowerCase(), driver);
  }

  public static LoadDriver resolve(String type) {
    if (type == null) {
      return null;
    }
    return DRIVERS.get(type.toLowerCase());
  }
}
