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

package cn.dbench.harness.bench.tsbs.generate;

import cn.dbench.harness.bench.tsbs.ShigSchema;
import cn.dbench.harness.bench.tsbs.TsbsTarget;
import cn.dbench.harness.bench.tsbs.serialize.KaiwudbSerializer;
import cn.dbench.harness.bench.tsbs.serialize.TdengineSerializer;
import cn.dbench.harness.bench.tsbs.serialize.TsbsSerializer;
import cn.dbench.harness.control.experiment.TsbsConfig;

import java.io.BufferedWriter;
import java.io.File;
import java.io.FileOutputStream;
import java.io.OutputStreamWriter;
import java.nio.charset.StandardCharsets;
import java.util.function.Consumer;

/** Generates TSBS data files in-process (no external Go binary). */
public final class TsbsDataGenerator {
  private TsbsDataGenerator() {}

  public static void generate(TsbsConfig cfg, TsbsTarget target, File outputFile) throws Exception {
    boolean shig = ShigSchema.isShig(cfg.getUseCase());
    if (!shig && !"cpu-only".equalsIgnoreCase(cfg.getUseCase())) {
      throw new IllegalArgumentException(
          "Java TSBS generator supports use-case cpu-only and shig, got: " + cfg.getUseCase());
    }
    if (shig) {
      if (cfg.getColumns() != 10) {
        throw new IllegalArgumentException("shig use-case requires columns=10");
      }
      if (target == TsbsTarget.POSTGRESQL) {
        throw new IllegalArgumentException(
            "shig use-case supports kaiwudb, TDengine, influxdb, and iotdb");
      }
    }
    final int orderQuantity = resolveOrderQuantity(cfg);
    TsbsSerializer serializer = newSerializer(target, cfg.getColumns());
    File parent = outputFile.getParentFile();
    if (parent != null) {
      parent.mkdirs();
    }
    try (BufferedWriter writer = new BufferedWriter(new OutputStreamWriter(
        new FileOutputStream(outputFile), StandardCharsets.UTF_8))) {
      Consumer<TsbsPoint> emit = point -> {
        try {
          serializer.serialize(point, writer);
        } catch (Exception e) {
          throw new IllegalStateException("serialize failed: " + e.getMessage(), e);
        }
      };
      if (shig) {
        new ShigSimulator(
            cfg.getScale(), cfg.getSeed(), cfg.getTimestampStart(), cfg.getTimestampEnd(),
            cfg.getLogInterval(), orderQuantity).forEachPoint(emit);
      } else {
        new CpuOnlySimulator(
            cfg.getScale(), cfg.getSeed(), cfg.getTimestampStart(), cfg.getTimestampEnd(),
            cfg.getLogInterval(), orderQuantity).forEachPoint(emit);
      }
      serializer.flush(writer);
    }
  }

  private static TsbsSerializer newSerializer(TsbsTarget target, int columns) {
    if (target.isKaiwudb() || target == TsbsTarget.POSTGRESQL
        || target == TsbsTarget.IOTDB || target == TsbsTarget.INFLUXDB) {
      return new KaiwudbSerializer(columns);
    }
    if (target == TsbsTarget.TDENGINE) {
      return new TdengineSerializer();
    }
    throw new IllegalArgumentException("unsupported target: " + target);
  }

  private static int resolveOrderQuantity(TsbsConfig cfg) {
    if (cfg.getOrderQuantity() > 0) {
      return cfg.getOrderQuantity();
    }
    return cfg.getWorkers() > 0 ? cfg.getWorkers() : cfg.getScale();
  }
}
