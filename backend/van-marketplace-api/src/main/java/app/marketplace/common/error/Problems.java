package app.marketplace.common.error;

import app.marketplace.common.web.RequestIdFilter;
import org.slf4j.MDC;
import org.springframework.http.HttpStatusCode;
import org.springframework.http.ProblemDetail;

/** Builds the one error format of the API: RFC 9457 plus {@code code} and {@code requestId}. */
public final class Problems {

    private Problems() {}

    public static ProblemDetail of(HttpStatusCode status, String code, String detail) {
        return complete(ProblemDetail.forStatusAndDetail(status, detail), code);
    }

    static ProblemDetail complete(ProblemDetail problem, String code) {
        problem.setProperty("code", code);
        problem.setProperty("requestId", MDC.get(RequestIdFilter.MDC_KEY));
        return problem;
    }
}
