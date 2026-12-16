/*
 * Copyright 2026 dbench-harness Contributors
 */
package cn.dbench.harness.metric;

import static org.junit.Assert.assertEquals;
import static org.junit.Assert.assertTrue;

import java.util.List;
import java.util.Map;

import org.junit.Before;
import org.junit.Test;

/**
 * Local PG/MySQL statements often complete in &lt;1ms. Integer ms truncation used
 * to emit serviceLatMs=0 with count&gt;0 and fail report gates.
 */
public class JdbcStatementMetricsSubMsTest {
  @Before
  public void setUp() {
    JdbcStatementMetrics.reset();
  }

  @Test
  public void fractionalMsPreservedInSnapshot() {
    // 200µs mean — was truncated to 0ms and rounded to 0.0 with round1.
    for (int i = 0; i < 100; i++) {
      JdbcStatementMetrics.record("SELECT c FROM sbtest1 WHERE id = ?", 0.2, false, 1);
    }
    List<Map<String, Object>> rows = JdbcStatementMetrics.snapshotRows();
    assertEquals(1, rows.size());
    double lat = ((Number) rows.get(0).get("serviceLatMs")).doubleValue();
    assertTrue("expected sub-ms lat>0, got " + lat, lat > 0);
    assertEquals(0.2, lat, 0.001);
    assertEquals(100L, ((Number) rows.get(0).get("count")).longValue());
  }

  @Test
  public void elapsedMsFromNanosIsFractional() throws Exception {
    long start = System.nanoTime();
    Thread.sleep(1);
    double ms = JdbcStatementMetrics.elapsedMs(start);
    assertTrue("elapsed should be >=1ms after sleep, got " + ms, ms >= 1.0);
    // Pure conversion of 500_000ns → 0.5ms (not truncated to 0).
    // Simulate by recording directly.
    JdbcStatementMetrics.record("UPDATE t SET x=1", 0.5, false, 1);
    double lat = ((Number) JdbcStatementMetrics.snapshotRows().get(0).get("serviceLatMs"))
        .doubleValue();
    assertEquals(0.5, lat, 0.001);
  }

  @Test
  public void roundServiceLatMsKeepsMicros() {
    assertEquals(0.0, JdbcStatementMetrics.roundServiceLatMs(0), 0.0);
    assertEquals(0.001, JdbcStatementMetrics.roundServiceLatMs(0.0014), 0.0);
    assertEquals(0.2, JdbcStatementMetrics.roundServiceLatMs(0.2004), 0.0);
    assertEquals(1.234, JdbcStatementMetrics.roundServiceLatMs(1.2344), 0.0);
  }
}
