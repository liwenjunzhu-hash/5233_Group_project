library(mergeTrace)
data(list = c("simulated_scores", "simulated_attendance", "simulated_survey"), package = "mergeTrace")
stopifnot(nrow(simulated_scores) == 784L, nrow(simulated_attendance) == 790L,
          nrow(simulated_survey) == 622L)
x <- merge_trace(list(scores = simulated_scores, attendance = simulated_attendance,
                      survey = simulated_survey), by = c("student_id", "year"))
stopifnot(nrow(x$data) == 810L, nrow(x$missing) == 598L,
          sum(x$missing$reason == "original_na") == 130L,
          sum(x$missing$reason == "unmatched_record") == 468L)
