import SwiftUI
import UniformTypeIdentifiers

// MARK: - Form Field Types

public enum FormFieldType: String, Codable, CaseIterable {
    case string
    case number
    case integer
    case boolean
    case enumValue = "enum"
    case array
    case object
    case file
    case date
    case dateTime = "date-time"
    case password
    case email
    case url
    case color
    case hidden
    
    public var inputType: InputFieldType {
        switch self {
        case .string, .enumValue, .object, .array:
            return .text
        case .number, .integer:
            return .number
        case .boolean:
            return .toggle
        case .file:
            return .filePicker
        case .date:
            return .datePicker
        case .dateTime:
            return .dateTimePicker
        case .password:
            return .secureField
        case .email:
            return .emailField
        case .url:
            return .urlField
        case .color:
            return .colorPicker
        case .hidden:
            return .hidden
        }
    }
}

public enum InputFieldType {
    case text
    case number
    case toggle
    case filePicker
    case datePicker
    case dateTimePicker
    case secureField
    case emailField
    case urlField
    case colorPicker
    case hidden
}

// MARK: - Form Field Definition

public struct FormFieldDefinition: Identifiable, Hashable {
    public let id: String
    public let name: String
    public let type: FormFieldType
    public let required: Bool
    public let description: String?
    public let defaultValue: Any?
    public let enumValues: [String]?
    public let minimum: Double?
    public let maximum: Double?
    public let pattern: String?
    public let format: String?
    public let minLength: Int?
    public let maxLength: Int?
    
    public init(
        id: String,
        name: String,
        type: FormFieldType = .string,
        required: Bool = false,
        description: String? = nil,
        defaultValue: Any? = nil,
        enumValues: [String]? = nil,
        minimum: Double? = nil,
        maximum: Double? = nil,
        pattern: String? = nil,
        format: String? = nil,
        minLength: Int? = nil,
        maxLength: Int? = nil
    ) {
        self.id = id
        self.name = name
        self.type = type
        self.required = required
        self.description = description
        self.defaultValue = defaultValue
        self.enumValues = enumValues
        self.minimum = minimum
        self.maximum = maximum
        self.pattern = pattern
        self.format = format
        self.minLength = minLength
        self.maxLength = maxLength
    }
    
    public func hash(into hasher: inout Hasher) {
        hasher.combine(id)
    }
    
    public static func == (lhs: FormFieldDefinition, rhs: FormFieldDefinition) -> Bool {
        lhs.id == rhs.id
    }
}

// MARK: - Form Field View

struct FormFieldView: View {
    let field: FormFieldDefinition
    @Binding var value: Any?
    @State private var textValue: String = ""
    @State private var numberValue: Double = 0
    @State private var boolValue: Bool = false
    @State private var selectedEnum: String = ""
    
    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            // Label
            HStack {
                Text(field.name)
                    .font(.subheadline)
                    .fontWeight(.medium)
                
                if field.required {
                    Text("*")
                        .foregroundStyle(.red)
                }
                
                Spacer()
            }
            
            // Description
            if let description = field.description, !description.isEmpty {
                Text(description)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            
            // Input field
            inputField
                .padding(.vertical, 4)
            
            // Validation error
            validationError
        }
    }
    
    @ViewBuilder
    private var inputField: some View {
        switch field.type {
        case .string, .hidden:
            TextField("Enter value", text: $textValue)
                .textFieldStyle(.roundedBorder)
                .onChange(of: textValue) { _, newValue in
                    value = newValue
                }
            
        case .password:
            SecureField("Enter password", text: $textValue)
                .textFieldStyle(.roundedBorder)
                .onChange(of: textValue) { _, newValue in
                    value = newValue
                }
            
        case .email:
            TextField("Enter email", text: $textValue)
                .textFieldStyle(.roundedBorder)
                .textContentType(.emailAddress)
                .onChange(of: textValue) { _, newValue in
                    value = newValue
                }
            
        case .url:
            TextField("Enter URL", text: $textValue)
                .textFieldStyle(.roundedBorder)
                .textContentType(.URL)
                .onChange(of: textValue) { _, newValue in
                    value = newValue
                }
            
        case .number, .integer:
            HStack {
                if let min = field.minimum {
                    Text("Min: \(Int(min))")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                
                Spacer()
                
                if let max = field.maximum {
                    Text("Max: \(Int(max))")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
            
            NumberField(
                value: $numberValue,
                minimum: field.minimum,
                maximum: field.maximum
            )
            .onChange(of: numberValue) { _, newValue in
                value = field.type == .integer ? Int(newValue) : newValue
            }
            
        case .boolean:
            Toggle(isOn: $boolValue) {
                Text(boolValue ? "Yes" : "No")
                    .foregroundStyle(.secondary)
            }
            .toggleStyle(.switch)
            .onChange(of: boolValue) { _, newValue in
                value = newValue
            }
            
        case .enumValue:
            Picker("Select", selection: $selectedEnum) {
                Text("Select...").tag("")
                ForEach(field.enumValues ?? [], id: \.self) { enumValue in
                    Text(enumValue).tag(enumValue)
                }
            }
            .pickerStyle(.menu)
            .onChange(of: selectedEnum) { _, newValue in
                value = newValue
            }
            
        case .date:
            DatePicker(
                "",
                selection: Binding(
                    get: { value as? Date ?? Date() },
                    set: { value = $0 }
                ),
                displayedComponents: .date
            )
            
        case .dateTime:
            DatePicker(
                "",
                selection: Binding(
                    get: { value as? Date ?? Date() },
                    set: { value = $0 }
                ),
                displayedComponents: [.date, .hourAndMinute]
            )
            
        case .color:
            ColorPicker(selection: Binding(
                get: {
                    if let hex = value as? String {
                        return Color(hex: hex) ?? .blue
                    }
                    return .blue
                },
                set: { newColor in
                    value = newColor.toHex()
                }
            )) {
                Text("Select color")
            }
            
        case .file:
            FilePickerField(value: Binding(
                get: { value as? URL },
                set: { value = $0 }
            ))
            
        case .array, .object:
            TextField("JSON", text: $textValue, axis: .vertical)
                .textFieldStyle(.roundedBorder)
                .font(.system(.body, design: .monospaced))
                .lineLimit(3...8)
                .onChange(of: textValue) { _, newValue in
                    if let data = newValue.data(using: .utf8),
                       let json = try? JSONSerialization.jsonObject(with: data) {
                        value = json
                    }
                }
        }
    }
    
    @ViewBuilder
    private var validationError: some View {
        if field.required && isEmpty {
            Text("This field is required")
                .font(.caption)
                .foregroundStyle(.red)
        } else if let pattern = field.pattern, !textValue.isEmpty {
            if let regex = try? NSRegularExpression(pattern: pattern) {
                let range = NSRange(textValue.startIndex..., in: textValue)
                if regex.firstMatch(in: textValue, range: range) == nil {
                    Text("Invalid format")
                        .font(.caption)
                        .foregroundStyle(.red)
                }
            }
        }
    }
    
    private var isEmpty: Bool {
        switch field.type {
        case .string, .password, .email, .url, .array, .object:
            return textValue.isEmpty
        case .number, .integer:
            return false
        case .boolean:
            return false
        case .enumValue:
            return selectedEnum.isEmpty
        case .file:
            return value == nil
        default:
            return false
        }
    }
}

// MARK: - Number Field

struct NumberField: View {
    @Binding var value: Double
    let minimum: Double?
    let maximum: Double?
    
    var body: some View {
        HStack {
            TextField("0", value: $value, format: .number)
                .textFieldStyle(.roundedBorder)
                .frame(width: 100)
            
            if let min = minimum, let max = maximum {
                Stepper("", value: $value, in: min...max)
                    .labelsHidden()
            }
        }
    }
}

// MARK: - File Picker Field

struct FilePickerField: View {
    @Binding var value: URL?
    @State private var showingFilePicker = false
    
    var body: some View {
        HStack {
            if let url = value {
                Text(url.lastPathComponent)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                
                Spacer()
                
                Button("Remove") {
                    value = nil
                }
                .buttonStyle(.bordered)
            } else {
                Button("Choose File") {
                    showingFilePicker = true
                }
                .buttonStyle(.bordered)
            }
        }
        .fileImporter(
            isPresented: $showingFilePicker,
            allowedContentTypes: [.data, .json, .text],
            allowsMultipleSelection: false
        ) { result in
            switch result {
            case .success(let urls):
                value = urls.first
            case .failure:
                break
            }
        }
    }
}

// MARK: - Form Container View

struct FormContainerView: View {
    let fields: [FormFieldDefinition]
    @Binding var values: [String: Any?]
    @State private var debouncedValues: [String: Any?] = [:]
    
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                ForEach(fields) { field in
                    FormFieldView(
                        field: field,
                        value: valueBinding(for: field.id)
                    )
                }
            }
            .padding()
        }
    }
    
    private func valueBinding(for fieldId: String) -> Binding<Any?> {
        Binding(
            get: { values[fieldId] ?? nil },
            set: { newValue in
                values[fieldId] = newValue
            }
        )
    }
}

// MARK: - Debounced Form View Model

@MainActor
final class FormViewModel: ObservableObject {
    @Published var values: [String: Any?] = [:]
    @Published var validationErrors: [String: String] = [:]
    @Published var isDirty = false
    
    private var debounceTask: Task<Void, Never>?
    
    init(fields: [FormFieldDefinition]) {
        // Initialize default values
        for field in fields {
            values[field.id] = field.defaultValue
        }
    }
    
    func updateValue(_ fieldId: String, _ value: Any?) {
        values[fieldId] = value
        isDirty = true
        
        // Debounced validation
        debounceTask?.cancel()
        debounceTask = Task {
            try? await Task.sleep(nanoseconds: 300_000_000) // 300ms
            if !Task.isCancelled {
                await validateField(fieldId)
            }
        }
    }
    
    func validateField(_ fieldId: String) async {
        // Simple validation
        validationErrors.removeValue(forKey: fieldId)
    }
    
    func validateAll() -> Bool {
        validationErrors.removeAll()
        
        for (fieldId, value) in values {
            if value == nil || (value as? String)?.isEmpty == true {
                validationErrors[fieldId] = "This field is required"
            }
        }
        
        return validationErrors.isEmpty
    }
    
    func reset() {
        values.removeAll()
        validationErrors.removeAll()
        isDirty = false
    }
    
    func getValuesJSON() -> Data? {
        try? JSONSerialization.data(withJSONObject: values.compactMapValues { $0 })
    }
}

// MARK: - Color Extension

extension Color {
    init?(hex: String) {
        var hexSanitized = hex.trimmingCharacters(in: .whitespacesAndNewlines)
        hexSanitized = hexSanitized.replacingOccurrences(of: "#", with: "")
        
        var rgb: UInt64 = 0
        guard Scanner(string: hexSanitized).scanHexInt64(&rgb) else { return nil }
        
        self.init(
            red: Double((rgb & 0xFF0000) >> 16) / 255.0,
            green: Double((rgb & 0x00FF00) >> 8) / 255.0,
            blue: Double(rgb & 0x0000FF) / 255.0
        )
    }
    
    func toHex() -> String {
        guard let components = NSColor(self).cgColor.components else { return "#000000" }
        
        let r = Int(components[0] * 255)
        let g = Int(components[1] * 255)
        let b = Int(components[2] * 255)
        
        return String(format: "#%02X%02X%02X", r, g, b)
    }
}

#Preview {
    @Previewable @State var values: [String: Any?] = [:]
    
    let fields = [
        FormFieldDefinition(id: "name", name: "Name", type: .string, required: true),
        FormFieldDefinition(id: "email", name: "Email", type: .email),
        FormFieldDefinition(id: "age", name: "Age", type: .integer, minimum: 0, maximum: 150),
        FormFieldDefinition(id: "active", name: "Active", type: .boolean),
        FormFieldDefinition(id: "status", name: "Status", type: .enumValue, enumValues: ["pending", "active", "inactive"])
    ]
    
    FormContainerView(fields: fields, values: $values)
        .frame(width: 400, height: 500)
}