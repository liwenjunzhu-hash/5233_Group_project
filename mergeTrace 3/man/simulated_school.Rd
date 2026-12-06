\name{simulated_school}
\alias{simulated_scores}
\alias{simulated_attendance}
\alias{simulated_survey}
\alias{simulated-scores}
\alias{simulated-attendance}
\alias{simulated-survey}
\docType{data}
\title{Simulated Student Scores, Attendance, and Survey Data}
\description{
Three synthetic school data frames for 2024 and 2025. Each uses
\code{student_id} and \code{year} as join keys. The sources include
missing measurements and student-year records present in only some sources.
The hyphenated dataset names are CSV copies of the corresponding underscore-named data frames, provided for inspection.
}
\format{
\describe{
  \item{\code{simulated_scores}}{784 rows with math and reading scores.}
  \item{\code{simulated_attendance}}{790 rows with days absent and late arrivals.}
  \item{\code{simulated_survey}}{622 rows with school belonging scores and weekly study hours.}
}
}
\usage{
data(simulated_scores)
data(simulated_attendance)
data(simulated_survey)
}
\keyword{datasets}
