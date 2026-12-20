# Entity Identification

## Prerequisite Maze: Curriculum and Timetable Management System

## 1. Student

Represents a university student enrolled in an academic program.

**Main attributes:**
- Student ID
- Full Name
- Email
- Admission Date
- Academic Status

## 2. Academic Program

Represents a degree program offered by a university department.

**Main attributes:**
- Program ID
- Program Name
- Degree Type
- Department

## 3. Curriculum Version

Represents a specific version of the academic requirements associated with a program.

**Main attributes:**
- Curriculum Version ID
- Version Name
- Effective Start Date
- Effective End Date
- Program ID

## 4. Course

Represents an academic course offered by the university.

**Main attributes:**
- Course ID
- Course Code
- Course Title
- Credit Hours
- Course Description

## 5. Curriculum Requirement

Represents a course requirement associated with a specific curriculum version.

**Main attributes:**
- Requirement ID
- Curriculum Version ID
- Course ID
- Requirement Category

## 6. Course Prerequisite

Represents a prerequisite relationship between academic courses.

**Main attributes:**
- Prerequisite ID
- Course ID
- Required Course ID
- Minimum Required Grade

## 7. Academic Term

Represents an academic semester or term.

**Main attributes:**
- Term ID
- Term Name
- Start Date
- End Date

## 8. Course Section

Represents an instance of a course offered during a specific academic term.

**Main attributes:**
- Section ID
- Course ID
- Term ID
- Section Number
- Capacity
- Section Status

## 9. Instructor

Represents an academic staff member responsible for teaching course sections.

**Main attributes:**
- Instructor ID
- Full Name
- Email
- Department

## 10. Classroom

Represents a physical room used for academic instruction.

**Main attributes:**
- Classroom ID
- Building
- Room Number
- Capacity

## 11. Section Meeting

Represents a scheduled meeting time for a course section.

**Main attributes:**
- Meeting ID
- Section ID
- Classroom ID
- Day of Week
- Start Time
- End Time

## 12. Registration

Represents a student's registration in a course section.

**Main attributes:**
- Registration ID
- Student ID
- Section ID
- Registration Date
- Registration Status
- Final Grade

## 13. Course Equivalency

Represents an approved academic equivalency between courses.

**Main attributes:**
- Equivalency ID
- Source Course ID
- Equivalent Course ID
- Approval Status
- Approval Date

## 14. Prerequisite Alternative Group

Represents a group of alternative prerequisite courses where satisfying one alternative may fulfill a prerequisite condition.

**Main attributes:**
- Alternative Group ID
- Target Course ID
- Group Description

## 15. Prerequisite Alternative

Represents a course included within an alternative prerequisite group.

**Main attributes:**
- Alternative ID
- Alternative Group ID
- Required Course ID

## 16. Section Instructor Assignment

Represents the assignment of instructors to course sections.

**Main attributes:**
- Assignment ID
- Section ID
- Instructor ID
- Teaching Role

## 17. Student Curriculum Assignment

Represents the curriculum version officially assigned to a student.

**Main attributes:**
- Assignment ID
- Student ID
- Curriculum Version ID
- Effective Date

## 18. Academic Exception

Represents an authorized exception to an academic requirement, such as a prerequisite waiver.

**Main attributes:**
- Exception ID
- Student ID
- Course ID
- Exception Type
- Approval Status
- Approved By
- Approval Date
- Reason

## 19. Course Offering Availability

Represents the planned availability of a course during a future academic term.

**Main attributes:**
- Availability ID
- Course ID
- Term ID
- Availability Status

## 20. Program Elective Category

Represents an elective requirement category within a curriculum version.

**Main attributes:**
- Elective Category ID
- Curriculum Version ID
- Category Name
- Minimum Required Credits
