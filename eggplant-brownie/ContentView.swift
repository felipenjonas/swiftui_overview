//
//  ContentView.swift
//  eggplant-brownie
//
//  Created by Felipe Gabriel Novais Jonas on 24/02/26.
//

import SwiftUI

func addAction() {
    print("Add clicked")
}

struct ContentView: View {
    var body: some View {
        VStack {
            HStack {
                Label("Name:", systemImage: "person")
                TextField("Lasanha", text: .constant(""))
            }
            HStack {
                Label("Happiness:", systemImage: "smiley")
                TextField("1 - sad 10 - happy", text: .constant(""))
                    .keyboardType(.numberPad)
            }
            Button(action: {
                addAction()
            }) {
                Text("Add")
            }
        }
        .padding()
    }
}

#Preview {
    ContentView()
}
