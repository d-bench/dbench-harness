package cn.dbench.harness.util;

/**
 * Verifies that the runtime classpath includes a complete dbench-harness build.
 */
public final class ClasspathVerifier {
  private static final String[] REQUIRED = {
      "cn.dbench.harness.control.ha.RecoveryResult",
      "cn.dbench.harness.control.ha.RecoveryDetector",
      "cn.dbench.harness.control.orchestrator.ExperimentOrchestrator",
      "cn.dbench.harness.report.ExperimentReportWriter",
  };

  private ClasspathVerifier() {}

  public static void verifyHaClasses() {
    for (String className : REQUIRED) {
      try {
        Class.forName(className);
      } catch (ClassNotFoundException e) {
        throw new IllegalStateException(
            "Missing class " + className + " on classpath. "
                + "Run 'mvn clean package -DskipTests' from the project root, "
                + "then restart ./runUIServer.sh (UI JVM must be restarted after rebuild).",
            e);
      }
    }
  }
}
