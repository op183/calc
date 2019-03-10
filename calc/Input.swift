//
//  Input.swift
//  calc
//
//  Created by Ivo Vacek on 06/08/2017.
//  Copyright © 2017 Ivo Vacek. All rights reserved.
//
import Foundation

enum EntryType {
    case azimuth
    case latitude
    case longitude
    case distance
    case invalid
}
func round(_ value: Double, toNearest: Double) -> Double {
    let n =  1.0/toNearest
    return round( value * n ) / n
    //return round(value / toNearest) * toNearest
}
struct Input {
    
    private var buffer = ""
    private var str = ""
    private var value = 0.0
    private var sign = 1.0
    private var entryType = EntryType.latitude
    let sep = ["\u{00b0}", "'", "\""]
    
    init(type: EntryType) {
        entryType = type
    }
    
    mutating func put(char: Character)->(String, Double) {
        guard "0123456789.±\n\u{232b}".contains(char) else { return (str, value) }
        
        if char == "\u{232b}" {
            if !buffer.isEmpty {
                buffer.removeLast()
            }
        }
        if char == "±" {
            sign *= -1.0
        }
        
        let dots = String(buffer.filter { $0 == "." }).count
        let dig = dots / 2  // number of int units (..)
        let dec = dots % 2  // decimal value if 1 (.)
        
        if buffer.isEmpty && char == "." {
            buffer.append("0")
        }
        
        if buffer.hasSuffix("..") && char != "\n" && char != "\u{232b}" && char != "±"{
            if char == "." || sep.count <= dig {
                
            } else {
                buffer.append(char)
            }
        } else if buffer.hasSuffix(".") && char == "." && entryType != .distance {
            buffer.append(".")
        } else if char == "." {
            if dec == 0 {
                buffer.append(char)
            }
        } else if char != "\n" && char != "\u{232b}" && char != "±" {
            buffer.append(char)
        }
        
        
        //let sign = buffer.hasPrefix("-") ? -1.0: 1.0
        let dms = buffer.components(separatedBy: "..").filter{ !$0.isEmpty }
        guard !dms.isEmpty else {
            sign = 1.0
            return ("", 0.0)
        }
        var excess = 0.0
        var res: [Double] = []
        value = 0.0
        
        for i in (1..<dms.count).reversed() {
            var v = round((Double(dms[i]) ?? 0) + excess, toNearest: 1e-10)
            excess = 0.0
            while !(v < 60.0) {
                v -= 60.0
                excess += 1
            }
            res.append(v)
            value += v
            value /= 60.0
        }
        
        var v = Double(dms[0]) ?? 0
        v += excess
        value += v
        res.append(v)
        value *= sign
        
        str = sign < 0.0 ? "-" : "+"
        res.reverse()
        var i = 0
        var r = 1e-10
        while i < res.count - 1 {
            str += "\(Int(res[i]))"
            str += sep[i]
            i += 1
            r *= 100
        }
        
        let suffix = entryType != .distance ? sep[i] : ""
        
        if buffer.hasSuffix("..") {
            str += "\(Int(round(res[i], toNearest: 1)))"
            str += sep[i]
        } else if buffer.hasSuffix(".") {
            str += "\(Int(round(res[i], toNearest: 1)))"
            str += char == "\n" ? suffix : "."
        } else {
            if dec == 0 {
                str += "\(Int(round(res[i], toNearest: 1)))"
                str += char == "\n" ? suffix : ""
            } else {
                if char == "\n" {
                    //str += "\(round(res[i], toNearest: r))"
                    str += "\(res[i])"
                    str += suffix
                } else {
                    str += "\(Int(res[i]))"
                    let tr = dms[dms.endIndex - 1].drop(while: { (c) -> Bool in
                        c != "."
                    })
                    str += tr
                }
            }
        }
        print("buffer:", buffer, dig, dec, "value:", value, str)
        return (str, value)
    }
}

