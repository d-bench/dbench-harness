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

package cn.dbench.harness.bench.util;

import static org.junit.jupiter.api.Assertions.assertFalse;
import static org.junit.jupiter.api.Assertions.assertTrue;

import java.sql.SQLException;

import org.junit.jupiter.api.Test;

class JdbcConnectionErrorsTest {
  @Test
  void kaiwuReplicaBreakerIsConnectionLike() {
    SQLException e = new SQLException(
        "ERROR: insert failed, reason:nodeID 1 insert failed, fail reason: "
            + "failed to send RPC: sending to all 3 replicas failed; "
            + "last error: unable to dial n2: breaker open;");
    assertTrue(JdbcConnectionErrors.isConnectionError(e));
    assertTrue(JdbcConnectionErrors.isRetryableSql(e));
  }

  @Test
  void ordinarySqlErrorNotConnection() {
    SQLException e = new SQLException("ERROR: syntax error at or near \"FOO\"");
    assertFalse(JdbcConnectionErrors.isConnectionError(e));
  }
}
