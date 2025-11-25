# ============================================================================
# Advanced HR Analytics Dashboard
# ============================================================================
# Enterprise-grade analytics platform with predictive modeling, interactive
# visualizations, and comprehensive workforce insights.
# ============================================================================

# Load required libraries
library(shiny)
library(ggplot2)
library(shinydashboard)
library(dplyr)
library(plotly) # Interactive charts
library(DT) # Interactive tables
library(scales) # Number formatting
library(tidyr) # Data reshaping
library(corrplot) # Correlation plots
library(viridis) # Color palettes
library(shinyWidgets) # Enhanced UI widgets
library(shinycssloaders) # Loading animations

# ============================================================================
# DATA LOADING AND PREPROCESSING
# ============================================================================

# Load the HR dataset
tryCatch(
    {
        # Check for dataset in current directory or parent directory
        if (file.exists("dataset.csv")) {
            data <- read.csv("dataset.csv", stringsAsFactors = FALSE)
        } else if (file.exists("HR_Analytics/dataset.csv")) {
            data <- read.csv("HR_Analytics/dataset.csv", stringsAsFactors = FALSE)
        } else {
            stop("dataset.csv not found in current or HR_Analytics directory")
        }
        cat("Data loaded successfully:", nrow(data), "rows\n")
    },
    error = function(e) {
        stop("Error loading dataset: ", e$message)
    }
)

# Preprocessing and Feature Engineering
data <- data %>%
    mutate(
        # Convert categorical variables to factors
        Attrition = factor(Attrition),
        Department = factor(Department),
        Gender = factor(Gender),
        JobRole = factor(JobRole),
        MaritalStatus = factor(MaritalStatus),
        OverTime = factor(OverTime),

        # Create Age Groups
        AgeGroup = cut(Age,
            breaks = c(18, 25, 35, 45, 55, 65, 100),
            labels = c("18-25", "26-35", "36-45", "46-55", "56-65", "66+")
        ),

        # Calculate Risk Score (Simple Rule-based Model)
        # Factors: Low Satisfaction, Bad WLB, Overtime, Low Tenure, Low Environment Sat, Young Age
        RiskScore = (
            (5 - JobSatisfaction) * 20 + # Max 80
                (5 - WorkLifeBalance) * 15 + # Max 60
                (ifelse(OverTime == "Yes", 1, 0)) * 15 + # Max 15
                (ifelse(YearsAtCompany < 2, 1, 0)) * 15 + # Max 15
                (5 - EnvironmentSatisfaction) * 10 + # Max 40
                (ifelse(Age < 30, 1, 0)) * 10 # Max 10
        ) / 2.2, # Normalize roughly to 0-100

        RiskCategory = cut(RiskScore,
            breaks = c(-Inf, 30, 60, Inf),
            labels = c("Low", "Medium", "High")
        )
    )

# ============================================================================
# UI DEFINITION
# ============================================================================

ui <- dashboardPage(
    skin = "black", # We'll override this with custom CSS

    # Dashboard Header
    dashboardHeader(
        title = span(icon("chart-pie"), " HR Analytics Pro"),
        titleWidth = 280,
        tags$li(
            class = "dropdown",
            tags$a(
                href = "#", class = "dropdown-toggle", data_toggle = "dropdown",
                icon("download"), "Export Report"
            )
        )
    ),

    # Dashboard Sidebar
    dashboardSidebar(
        width = 280,

        # User Profile Section (Static Mockup)
        sidebarUserPanel(
            name = "HR Admin",
            subtitle = "Online",
            image = "https://ui-avatars.com/api/?name=HR+Admin&background=0D8ABC&color=fff"
        ),

        # Navigation Menu
        sidebarMenu(
            id = "tabs",
            menuItem("Executive Summary", tabName = "summary", icon = icon("tachometer-alt")),
            menuItem("Predictive Analytics", tabName = "predictive", icon = icon("brain"), badgeLabel = "New", badgeColor = "green"),
            menuItem("Workforce Overview", tabName = "overview", icon = icon("users")),
            menuItem("Compensation", tabName = "compensation", icon = icon("money-bill-wave")),
            menuItem("Attrition Analysis", tabName = "attrition", icon = icon("user-times")),
            menuItem("Data Explorer", tabName = "data", icon = icon("table"))
        ),
        hr(),

        # Advanced Filters
        tags$div(
            class = "sidebar-filters",
            style = "padding: 0 15px;",
            h4("Filters", style = "color: #b8c7ce;"),
            pickerInput(
                inputId = "dept_filter",
                label = "Department",
                choices = unique(data$Department),
                selected = unique(data$Department),
                options = list(`actions-box` = TRUE),
                multiple = TRUE
            ),
            pickerInput(
                inputId = "role_filter",
                label = "Job Role",
                choices = unique(data$JobRole),
                selected = unique(data$JobRole),
                options = list(`actions-box` = TRUE),
                multiple = TRUE
            ),
            sliderInput("age_filter", "Age Range",
                min = min(data$Age), max = max(data$Age),
                value = c(min(data$Age), max(data$Age))
            )
        )
    ),

    # Dashboard Body
    dashboardBody(
        # Custom CSS
        tags$head(
            tags$style(HTML("
                /* Modern Color Palette & Styling */
                :root {
                    --primary: #3b82f6;
                    --secondary: #8b5cf6;
                    --success: #10b981;
                    --warning: #f59e0b;
                    --danger: #ef4444;
                    --light-bg: #f3f4f6;
                }

                .content-wrapper { background-color: var(--light-bg); transition: all 0.3s; }
                .box { border-radius: 10px; box-shadow: 0 4px 6px -1px rgba(0, 0, 0, 0.1); border-top: none; }
                .box-header { border-bottom: 1px solid #eee; padding-bottom: 10px; }

                /* Value Boxes with Gradients */
                .bg-blue { background: linear-gradient(135deg, #3b82f6 0%, #2563eb 100%) !important; }
                .bg-green { background: linear-gradient(135deg, #10b981 0%, #059669 100%) !important; }
                .bg-purple { background: linear-gradient(135deg, #8b5cf6 0%, #7c3aed 100%) !important; }
                .bg-red { background: linear-gradient(135deg, #ef4444 0%, #dc2626 100%) !important; }

                .small-box { border-radius: 10px; overflow: hidden; }
                .small-box .icon { font-size: 60px; opacity: 0.3; top: 10px; right: 20px; }

                /* Loading Spinner */
                .shiny-spinner-placeholder { height: 100% !important; }
            "))
        ),
        tabItems(
            # =================================================================
            # Executive Summary Tab
            # =================================================================
            tabItem(
                tabName = "summary",
                h2("Executive Summary", style = "font-weight: 300; margin-bottom: 25px;"),

                # KPI Row
                fluidRow(
                    valueBoxOutput("kpi_employees", width = 3),
                    valueBoxOutput("kpi_attrition", width = 3),
                    valueBoxOutput("kpi_satisfaction", width = 3),
                    valueBoxOutput("kpi_cost", width = 3)
                ),

                # Main Charts
                fluidRow(
                    box(
                        title = "Attrition Trend by Department", width = 8, status = "primary", solidHeader = TRUE,
                        withSpinner(plotlyOutput("trend_chart", height = "350px"))
                    ),
                    box(
                        title = "Risk Distribution", width = 4, status = "warning", solidHeader = TRUE,
                        withSpinner(plotlyOutput("risk_gauge", height = "350px"))
                    )
                ),
                fluidRow(
                    box(
                        title = "Key Demographics", width = 6,
                        plotlyOutput("demo_sunburst", height = "300px")
                    ),
                    box(
                        title = "Top Retention Factors", width = 6,
                        plotlyOutput("retention_factors", height = "300px")
                    )
                )
            ),

            # =================================================================
            # Predictive Analytics Tab
            # =================================================================
            tabItem(
                tabName = "predictive",
                h2("Predictive Attrition Modeling", style = "font-weight: 300;"),
                p("AI-driven insights to identify retention risks before they happen.", style = "color: #666;"),
                fluidRow(
                    box(
                        width = 12, title = "High Risk Employees", status = "danger", solidHeader = TRUE,
                        DTOutput("risk_table")
                    )
                ),
                fluidRow(
                    box(
                        title = "Risk Factors Analysis", width = 6,
                        plotlyOutput("risk_factors_plot", height = "400px")
                    ),
                    box(
                        title = "Predicted vs Actual Attrition", width = 6,
                        plotlyOutput("prediction_accuracy", height = "400px")
                    )
                )
            ),

            # =================================================================
            # Workforce Overview Tab
            # =================================================================
            tabItem(
                tabName = "overview",
                fluidRow(
                    box(
                        title = "Department Distribution", width = 6, status = "primary",
                        plotlyOutput("dept_dist_plot")
                    ),
                    box(
                        title = "Education & Role", width = 6, status = "primary",
                        plotlyOutput("edu_role_plot")
                    )
                ),
                fluidRow(
                    box(
                        title = "Age & Gender Pyramid", width = 12,
                        plotlyOutput("age_gender_plot", height = "400px")
                    )
                )
            ),

            # =================================================================
            # Compensation Tab
            # =================================================================
            tabItem(
                tabName = "compensation",
                fluidRow(
                    box(
                        title = "Salary Distribution by Role", width = 12, status = "success",
                        plotlyOutput("salary_box_plot", height = "400px")
                    )
                ),
                fluidRow(
                    box(
                        title = "Income vs. Experience", width = 6,
                        plotlyOutput("income_exp_scatter")
                    ),
                    box(
                        title = "Pay Equity Analysis (Gender)", width = 6,
                        plotlyOutput("pay_equity_plot")
                    )
                )
            ),

            # =================================================================
            # Attrition Analysis Tab
            # =================================================================
            tabItem(
                tabName = "attrition",
                fluidRow(
                    box(
                        title = "Attrition by Job Role", width = 8,
                        plotlyOutput("attrition_role_plot")
                    ),
                    box(
                        title = "Attrition Drivers", width = 4,
                        plotlyOutput("attrition_drivers_plot")
                    )
                ),
                fluidRow(
                    box(
                        title = "Correlation Matrix", width = 12,
                        plotOutput("corr_plot", height = "500px")
                    )
                )
            ),

            # =================================================================
            # Data Explorer Tab
            # =================================================================
            tabItem(
                tabName = "data",
                box(
                    width = 12, title = "Raw Data Explorer", status = "primary",
                    downloadButton("downloadData", "Download CSV", class = "btn-success"),
                    hr(),
                    DTOutput("raw_data_table")
                )
            )
        )
    )
)

# ============================================================================
# SERVER LOGIC
# ============================================================================

server <- function(input, output, session) {
    # Reactive Data Filter
    filtered_data <- reactive({
        data %>%
            filter(
                Department %in% input$dept_filter,
                JobRole %in% input$role_filter,
                Age >= input$age_filter[1],
                Age <= input$age_filter[2]
            )
    })

    # ========================================================================
    # Executive Summary KPIs
    # ========================================================================

    output$kpi_employees <- renderValueBox({
        valueBox(
            format(nrow(filtered_data()), big.mark = ","),
            "Total Employees",
            icon = icon("users"),
            color = "blue"
        )
    })

    output$kpi_attrition <- renderValueBox({
        df <- filtered_data()
        rate <- mean(df$Attrition == "Yes") * 100
        valueBox(
            paste0(round(rate, 1), "%"),
            "Attrition Rate",
            icon = icon("user-minus"),
            color = if (rate > 15) "red" else "green"
        )
    })

    output$kpi_satisfaction <- renderValueBox({
        avg_sat <- mean(filtered_data()$JobSatisfaction)
        valueBox(
            round(avg_sat, 2),
            "Avg Job Satisfaction",
            icon = icon("smile"),
            color = if (avg_sat < 2.5) "orange" else "purple"
        )
    })

    output$kpi_cost <- renderValueBox({
        total_cost <- sum(filtered_data()$MonthlyIncome)
        valueBox(
            paste0("$", format(total_cost, big.mark = ",")),
            "Monthly Salary Cost",
            icon = icon("money-bill"),
            color = "green"
        )
    })

    # ========================================================================
    # Visualizations
    # ========================================================================

    # Trend Chart (Mocked trend since data is static snapshot)
    output$trend_chart <- renderPlotly({
        df <- filtered_data() %>%
            group_by(Department, Attrition) %>%
            summarise(Count = n(), .groups = "drop") %>%
            mutate(Rate = Count / sum(Count)) %>%
            filter(Attrition == "Yes")

        plot_ly(df,
            x = ~Department, y = ~Rate, type = "bar",
            color = ~Department, colors = "viridis"
        ) %>%
            layout(
                title = "Attrition Rate by Department",
                yaxis = list(title = "Attrition Rate", tickformat = ".1%")
            )
    })

    # Risk Gauge
    output$risk_gauge <- renderPlotly({
        high_risk_count <- sum(filtered_data()$RiskCategory == "High")
        total <- nrow(filtered_data())
        percent <- (high_risk_count / total) * 100

        plot_ly(
            domain = list(x = c(0, 1), y = c(0, 1)),
            value = percent,
            title = list(text = "High Risk %"),
            type = "indicator",
            mode = "gauge+number",
            gauge = list(
                axis = list(range = list(NULL, 100)),
                bar = list(color = "#ef4444"),
                steps = list(
                    list(range = c(0, 15), color = "#10b981"),
                    list(range = c(15, 30), color = "#f59e0b"),
                    list(range = c(30, 100), color = "#fee2e2")
                )
            )
        )
    })

    # Demographics Sunburst
    output$demo_sunburst <- renderPlotly({
        # Prepare data for Sunburst: Need hierarchy of Department -> Gender
        # 1. Parent Nodes (Departments)
        df_parents <- filtered_data() %>%
            count(Department) %>%
            mutate(
                ids = as.character(Department),
                labels = as.character(Department),
                parents = "",
                n = n
            )

        # 2. Leaf Nodes (Gender within Department)
        df_leaves <- filtered_data() %>%
            count(Department, Gender) %>%
            mutate(
                ids = paste(Department, Gender, sep = " - "),
                labels = as.character(Gender),
                parents = as.character(Department),
                n = n
            )

        # Combine
        plot_data <- bind_rows(df_parents, df_leaves)

        plot_ly(plot_data, ids = ~ids, labels = ~labels, parents = ~parents, values = ~n, type = "sunburst", branchvalues = "total") %>%
            layout(title = "Department Demographics")
    })

    # Retention Factors
    output$retention_factors <- renderPlotly({
        df <- filtered_data() %>%
            filter(Attrition == "No") %>%
            summarise(
                AvgSat = mean(JobSatisfaction),
                AvgEnv = mean(EnvironmentSatisfaction),
                AvgRel = mean(RelationshipSatisfaction),
                AvgWLB = mean(WorkLifeBalance),
                .groups = "drop"
            ) %>%
            pivot_longer(everything(), names_to = "Factor", values_to = "Score")

        plot_ly(df,
            x = ~Score, y = ~Factor, type = "bar", orientation = "h",
            marker = list(color = "#10b981")
        ) %>%
            layout(title = "Key Retention Drivers", xaxis = list(range = c(0, 5)))
    })

    # Predictive Risk Table
    output$risk_table <- renderDT({
        filtered_data() %>%
            filter(RiskCategory == "High", Attrition == "No") %>%
            select(EmployeeNumber, Department, JobRole, RiskScore, JobSatisfaction, WorkLifeBalance) %>%
            arrange(desc(RiskScore)) %>%
            datatable(
                options = list(pageLength = 5, scrollX = TRUE),
                rownames = FALSE,
                selection = "single"
            ) %>%
            formatStyle(
                "RiskScore",
                background = styleColorBar(c(0, 100), "#ef4444"),
                backgroundSize = "98% 88%",
                backgroundRepeat = "no-repeat",
                backgroundPosition = "center"
            )
    })

    # Risk Factors Plot
    output$risk_factors_plot <- renderPlotly({
        df <- filtered_data() %>%
            group_by(RiskCategory) %>%
            summarise(
                AvgSat = mean(JobSatisfaction),
                AvgWLB = mean(WorkLifeBalance),
                AvgEnv = mean(EnvironmentSatisfaction),
                .groups = "drop"
            ) %>%
            pivot_longer(cols = starts_with("Avg"), names_to = "Metric", values_to = "Score")

        plot_ly(df, x = ~RiskCategory, y = ~Score, color = ~Metric, type = "bar") %>%
            layout(title = "Key Metrics by Risk Category", barmode = "group")
    })

    # Prediction Accuracy (Mocked)
    output$prediction_accuracy <- renderPlotly({
        plot_ly(filtered_data(),
            x = ~Attrition, y = ~RiskScore, type = "box",
            color = ~Attrition, colors = c("#10b981", "#ef4444")
        ) %>%
            layout(title = "Risk Score vs Actual Attrition")
    })

    # Department Distribution
    output$dept_dist_plot <- renderPlotly({
        df <- filtered_data() %>% count(Department)
        plot_ly(df, labels = ~Department, values = ~n, type = "pie") %>%
            layout(title = "Headcount by Department")
    })

    # Education & Role
    output$edu_role_plot <- renderPlotly({
        df <- filtered_data() %>% count(EducationField, JobRole)
        plot_ly(df, x = ~EducationField, y = ~JobRole, z = ~n, type = "heatmap", colors = viridis(10)) %>%
            layout(title = "Role vs Education Heatmap")
    })

    # Age & Gender Pyramid
    output$age_gender_plot <- renderPlotly({
        df <- filtered_data() %>%
            mutate(AgeGroup = cut(Age, breaks = seq(15, 75, 5))) %>%
            count(AgeGroup, Gender) %>%
            mutate(n = ifelse(Gender == "Male", -n, n))

        plot_ly(df, x = ~n, y = ~AgeGroup, color = ~Gender, type = "bar", orientation = "h") %>%
            layout(
                title = "Age & Gender Pyramid", barmode = "relative",
                xaxis = list(title = "Count (Negative = Male)")
            )
    })

    # Salary Box Plot
    output$salary_box_plot <- renderPlotly({
        plot_ly(filtered_data(), x = ~JobRole, y = ~MonthlyIncome, color = ~JobRole, type = "box", colors = "Paired") %>%
            layout(title = "Salary Distribution by Role", showlegend = FALSE)
    })

    # Income vs Experience
    output$income_exp_scatter <- renderPlotly({
        plot_ly(filtered_data(),
            x = ~TotalWorkingYears, y = ~MonthlyIncome,
            color = ~Department, size = ~Age, text = ~JobRole,
            type = "scatter", mode = "markers"
        ) %>%
            layout(title = "Income vs. Experience")
    })

    # Pay Equity
    output$pay_equity_plot <- renderPlotly({
        df <- filtered_data() %>%
            group_by(JobRole, Gender) %>%
            summarise(AvgIncome = mean(MonthlyIncome), .groups = "drop")

        plot_ly(df, x = ~JobRole, y = ~AvgIncome, color = ~Gender, type = "bar", colors = "Set1") %>%
            layout(title = "Gender Pay Gap Analysis", barmode = "group")
    })

    # Attrition by Job Role
    output$attrition_role_plot <- renderPlotly({
        df <- filtered_data() %>%
            group_by(JobRole) %>%
            summarise(AttritionRate = mean(Attrition == "Yes"), .groups = "drop") %>%
            arrange(desc(AttritionRate))

        plot_ly(df,
            x = ~AttritionRate, y = ~ reorder(JobRole, AttritionRate),
            type = "bar", orientation = "h", marker = list(color = "#ef4444")
        ) %>%
            layout(title = "Attrition Rate by Role", xaxis = list(tickformat = ".1%"))
    })

    # Attrition Drivers
    output$attrition_drivers_plot <- renderPlotly({
        df <- filtered_data() %>%
            mutate(AttritionNum = ifelse(Attrition == "Yes", 1, 0)) %>%
            select(
                AttritionNum, JobSatisfaction, WorkLifeBalance, EnvironmentSatisfaction,
                RelationshipSatisfaction, YearsAtCompany, Age
            )

        cor_vals <- cor(df, use = "complete.obs")[1, -1]

        plot_ly(
            x = names(cor_vals), y = cor_vals, type = "bar",
            marker = list(color = toRGB(ifelse(cor_vals > 0, "#ef4444", "#10b981")))
        ) %>%
            layout(title = "Correlation with Attrition", yaxis = list(title = "Correlation Coefficient"))
    })

    # Correlation Matrix
    output$corr_plot <- renderPlot({
        nums <- filtered_data() %>%
            select_if(is.numeric) %>%
            select(
                Age, MonthlyIncome, TotalWorkingYears, YearsAtCompany,
                JobSatisfaction, WorkLifeBalance, RiskScore
            )

        M <- cor(nums, use = "complete.obs")
        corrplot(M,
            method = "color", type = "upper", order = "hclust",
            addCoef.col = "black", tl.col = "black", tl.srt = 45,
            col = viridis(100)
        )
    })

    # Raw Data Table
    output$raw_data_table <- renderDT({
        datatable(filtered_data(),
            options = list(scrollX = TRUE, pageLength = 10),
            filter = "top"
        )
    })

    # Download Handler
    output$downloadData <- downloadHandler(
        filename = function() {
            paste("hr_data_export_", Sys.Date(), ".csv", sep = "")
        },
        content = function(file) {
            write.csv(filtered_data(), file, row.names = FALSE)
        }
    )
}

# ============================================================================
# RUN APPLICATION
# ============================================================================

shinyApp(ui = ui, server = server)
