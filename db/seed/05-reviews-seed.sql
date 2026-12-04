-- =============================================
-- Member 5 (Dulen): Seed Data for dbo.Reviews (10 rows)
-- Requires: Assignments 1..5 to exist
-- =============================================

INSERT INTO dbo.Reviews (AssignmentId, ReviewDirection, Rating, Comment, CreatedAt)
VALUES
    (1, N'ClientToFreelancer', 5, N'Delivered the customer support chatbot ahead of schedule with clean documentation.', '2026-11-05T10:15:00'),
    (1, N'FreelancerToClient', 5, N'Clear requirements and fast milestone approval.', '2026-11-05T14:30:00'),
    (2, N'ClientToFreelancer', 4, N'Strong RAG pipeline implementation; minor UI polish requested and fixed quickly.', '2026-11-10T09:00:00'),
    (2, N'FreelancerToClient', 5, N'Great communication throughout the sprint.', '2026-11-10T16:45:00'),
    (3, N'ClientToFreelancer', 5, N'Accurate invoice OCR extraction model and well-structured API.', '2026-11-14T11:20:00'),
    (3, N'FreelancerToClient', 4, N'Prompt payment release after final submission.', '2026-11-15T08:10:00'),
    (4, N'ClientToFreelancer', 3, N'Model accuracy met baseline expectations, though delivery took an extra day.', '2026-11-20T13:05:00'),
    (4, N'FreelancerToClient', 4, N'Scope was clear once test dataset was shared.', '2026-11-21T07:50:00'),
    (5, N'ClientToFreelancer', 5, N'Excellent prompt-engineering and evaluation report.', '2026-11-28T15:40:00'),
    (5, N'FreelancerToClient', 5, N'Very cooperative client and smooth escrow release.', '2026-11-29T12:00:00');
GO