//
//  ViewController.swift
//  calc
//
//  Created by Ivo Vacek on 04/08/2017.
//  Copyright © 2017 Ivo Vacek. All rights reserved.
//

import UIKit
import AudioToolbox


struct Entry {
    var idx = 0
    var arr: [(label: UILabel, stringValue: UILabel, value: Double, type: EntryType)]
    mutating func next()->EntryType {
        if arr.isEmpty {
            idx = -1
            return .invalid
        }
        idx = (idx + 1) % arr.count
        let label = arr[idx].label
        // reset
        for a in arr {
            a.label.backgroundColor = nil
        }
        label.backgroundColor = UIColor.orange //UIColor(white: 0.95, alpha: 1.0)
        return arr[idx].type
    }
    mutating func set(text: String, value: Double) {
        arr[idx].stringValue.text = text
        arr[idx].value = value
    }
}

enum AngleFormat {
    case d, dm, dms
    mutating func next() {
        switch self {
        case .d:
            self = .dm
        case .dm:
            self = .dms
        case .dms:
            self = .d
        }
    }
}
enum DistanceFormat {
    case m, ft, Nm
    mutating func next() {
        switch self {
        case .m:
            self = .ft
        case .ft:
            self = .Nm
        case .Nm:
            self = .m
        }
    }
}
    
enum ResultType {
    case direct, inverse
}

extension Double {
    func deg(angleFormat: AngleFormat)->String {
        let sign = self < 0 ? "-" : "+"
        switch angleFormat{
        case .d:
            //let deg = calc.round(self, toNearest: 0.00000001)
            return "\(self)\u{00b0}"
        case .dm:
            var deg = Int(abs(self))
            let min = (abs(self) - Double(deg))*60.0
            var rmin = calc.round(min, toNearest: 0.000001)
            if rmin < 60.0 {} else {
                rmin -= 60.0
                deg += 1
            }
            return "\(sign)\(deg)\u{00b0}\(rmin)'"
        case .dms:
            var deg = Int(abs(self))
            let min = (abs(self) - Double(deg))*60.0
            var minI = Int(min)
            let sec = (min - Double(minI))*60.0
            var rsec = calc.round(sec, toNearest: 0.0001)
            if rsec < 60.0 {} else {
                rsec -= 60.0
                minI += 1
            }
            if minI < 60 {} else {
                minI -= 60
                deg += 1
            }
            return "\(sign)\(deg)\u{00b0}\(minI)'\(rsec)\""
        }
    }
    func dist(distanceFormat: DistanceFormat) -> String {
        switch distanceFormat {
        case .m:
            let res = calc.round(self, toNearest: 0.0001)
            return "\(res) m"
        case .ft:
            let res = calc.round(self*3.28084, toNearest: 0.001)
            return "\(res) ft"
        case .Nm:
            let res = calc.round(self*0.000539957, toNearest: 0.000001)
            return "\(res) Nm"
        }
    }
}

struct Result {
    var lat1 = 0.0
    var lon1 = 0.0
    var lat2 = 0.0
    var lon2 = 0.0
    var dist12 = 0.0
    var azi12 = 0.0
    var resultType = ResultType.direct
}

class ViewController: UIViewController {
    // result and input
    @IBOutlet weak var label0: UILabel!
    @IBOutlet weak var label1: UILabel!
    
    // ref
    @IBOutlet weak var ref0: UILabel!
    @IBOutlet weak var ref1: UILabel!    
    @IBOutlet weak var refLatitude: UILabel!
    @IBOutlet weak var refLongitude: UILabel!
    
    // action data
    @IBOutlet weak var data0: UILabel!
    @IBOutlet weak var data0entry: UILabel!
    @IBOutlet weak var data1: UILabel!
    @IBOutlet weak var data1entry: UILabel!
    
    @IBOutlet weak var sel: UIButton!
    @IBOutlet weak var solution: UIButton!
    @IBOutlet weak var bs: UIButton!
    @IBOutlet weak var enter: UIButton!
    
    func click() {
        let systemSoundId: SystemSoundID = 1104
        AudioServicesPlaySystemSound(systemSoundId)
    }
    
    func clickError() {
        let systemSoundId: SystemSoundID = 1111
        AudioServicesPlaySystemSound(systemSoundId)
    }
    
    func solve()->Result {
        // init solver
        let a = 6378137.0, f = 1/298.257223563; /* WGS84 */
        var g = geod_geodesic()
        geod_init(&g, a, f)
        
        let p = entryParameters.arr.map { (a) -> Double in
            a.value
        }
        let t = entryParameters.arr[2].type
        if t == .azimuth {
            var lat2 = 0.0
            var lon2 = 0.0
            var azi2 = 0.0
            var dist = 0.0
            switch currentDistanceFormat {
            case .m:
                dist = p[3]
            case .ft:
                dist = p[3]/3.28084
            case .Nm:
                dist = p[3]/0.000539957
            }
            geod_direct(&g, p[0], p[1], p[2], dist, &lat2, &lon2, &azi2)
            print("direct", p, lat2, lon2, azi2)
            return Result(lat1: p[0], lon1: p[1], lat2: lat2, lon2: lon2, dist12: dist, azi12: p[2],  resultType: .direct)
        } else {
            var s12 = 0.0
            var azi1 = 0.0
            var azi2 = 0.0
            geod_inverse(&g, p[0], p[1], p[2], p[3], &s12, &azi1, &azi2);
            print("inverse", p, s12, azi1, azi2)
            return Result(lat1: p[0], lon1: p[1], lat2: p[2], lon2: p[3], dist12: s12, azi12: azi1, resultType: .inverse)
        }
    }
    
    @IBAction func numbers(_ sender: UIButton) {
        // entry field is label1
        guard let l = sender.titleLabel, let s = l.text else { return } // it should never happen
        var entry: (String, Double)
        click()
        switch s {
        case "\u{21b5}":
            entry = input.put(char: Character("\n"))
            if !entry.0.isEmpty {
                entryParameters.set(text: entry.0, value: entry.1)
                //next(UIButton(type: .infoLight))
            } else {
                let c = entryParameters.arr.filter({ (a) -> Bool in
                    return a.value.isNaN
                }).count
                if c > 0 {
                    clickError()
                } else {
                    if label0.text == nil {
                        let r = solve()
                        currenResult = r
                        switch r.resultType {
                        case .direct:
                            label0.text = "φ\u{2081} \(r.lat2.deg(angleFormat: currentAngelFormat))"
                            label1.text = "λ\u{2081} \(r.lon2.deg(angleFormat: currentAngelFormat))"
                        case .inverse:
                            let azi = (r.azi12 + 360.0).truncatingRemainder(dividingBy: 360.0)
                            label0.text = "α\u{2080}\u{2081} \(azi.deg(angleFormat: .d))"
                            label1.text = "σ\u{2080}\u{2081} \(r.dist12.dist(distanceFormat: currentDistanceFormat))"
                        }
                    } else {
                        print("copy")
                    }
                    return
                }
            }
            input = Input(type: entryType)
        case "\u{21a4}": entry = input.put(char: "\u{232b}")
        default: entry = input.put(char: Character(s))
        }
        label0.text = nil
        label1.text = s == "\u{21b5}" ? "" : entry.0
        print(entry.0, entry.1)
    }
    
    
    @IBAction func solver(_ sender: UIButton) {
        click()
        if entryParameters.idx < 2 {
            entryParameters.idx = 1
            entryType = entryParameters.next()
            input = Input(type: entryType)
            return
        }
        label0.text = nil
        label1.text = nil
        if entryParameters.arr[2].type == .azimuth {
            // set inverse solution
            data0.text = "φ\u{2081}"
            data0entry.text = nil
            data1.text = "λ\u{2081}"
            data1entry.text = nil
            entryParameters.arr[2].type = .latitude
            entryParameters.arr[2].value = .nan
            entryParameters.arr[3].type = .longitude
            entryParameters.arr[3].value = .nan
        } else {
            data0.text = "α\u{2081}"
            data0entry.text = nil
            switch currentDistanceFormat {
            case .m:
                data1.text = "[m]"
            case .ft:
                data1.text = "[ft]"
            case .Nm:
                data1.text = "[Nm]"
            }
            //data1.text = "σ\u{2080}\u{2081}"
            data1entry.text = nil
            entryParameters.arr[2].type = .azimuth
            entryParameters.arr[2].value = .nan
            entryParameters.arr[3].type = .distance
            entryParameters.arr[3].value = .nan
        }
        entryParameters.idx = 1
        entryType = entryParameters.next()
        input = Input(type: entryType)

    }
    
    @IBAction func next(_ sender: UIButton) {
        click()
        entryType = entryParameters.next()
        input = Input(type: entryType)
        label1.text = nil
        label0.text = nil
    }
    
    // initialy
    var entryParameters: Entry = Entry(idx: -1, arr: [])
    var entryType = EntryType.invalid
    
    // ref latitude
    var input = Input(type: .invalid)
    
    override func viewDidLoad() {
        super.viewDidLoad()
        //bs.titleLabel?.text = "\u{232b}"
        bs.setTitle("\u{21a4}", for: .normal)
        solution.setTitle("\u{21a8}", for: .normal)
        sel.setTitle("\u{21e5}", for: .normal)
        enter.setTitle("\u{21b5}", for: .normal)
        // reset defaults
        label1.text = nil
        label0.text = nil
        ref0.text = "φ\u{2080}"
        ref0.backgroundColor = nil //UIColor(white: 0.95, alpha: 1.0)
        ref1.text = "λ\u{2080}"
        data0.text = "α\u{2081}"
        data0entry.text = nil
        switch currentDistanceFormat {
        case .m:
            data1.text = "[m]"
        case .ft:
            data1.text = "[ft]"
        case .Nm:
            data1.text = "[Nm]"
        }
        ref1.backgroundColor = nil
        data0.backgroundColor = nil //UIColor(white: 0.95, alpha: 1.0)
        data1.backgroundColor = nil //UIColor(white: 0.95, alpha: 1.0)
        
        // initialy setup for direct solution
        entryParameters = Entry(idx: -1, arr: [
            (label: ref0, stringValue: refLatitude, value: .nan, type: .latitude),
            (label: ref1, stringValue: refLongitude, value: .nan, type: .longitude),
            (label: data0, stringValue: data0entry, value: .nan, type: .azimuth),
            (label: data1, stringValue: data1entry, value: .nan, type: .distance)
            ])
        entryType = entryParameters.next()
        input = Input(type: entryType) // first entry

        // Do any additional setup after loading the view, typically from a nib.
        let tap0 = UITapGestureRecognizer(target: self, action: #selector(changeLabel1Format))
        let tap1 = UITapGestureRecognizer(target: self, action: #selector(changeLabel1Format))
        //tap1.numberOfTapsRequired = 1
        //tap1.numberOfTouchesRequired = 1
        label0.addGestureRecognizer(tap0)
        label0.isUserInteractionEnabled = true
        label1.addGestureRecognizer(tap1)
        label1.isUserInteractionEnabled = true
        
        let tap2 = UITapGestureRecognizer(target: self, action: #selector(changeData1Format))
        //tap2.numberOfTapsRequired = 1
        //tap2.numberOfTouchesRequired = 1
        data1.addGestureRecognizer(tap2)
        data1.isUserInteractionEnabled = true

    }
    
    var currentDistanceFormat = DistanceFormat.m
    var currentAngelFormat = AngleFormat.d
    var currenResult = Result()
    
    @objc func changeLabel1Format() {
        click()
        switch currenResult.resultType {
        case .inverse:
            currentDistanceFormat.next()
            label1.text = "σ\u{2080}\u{2081} \(currenResult.dist12.dist(distanceFormat: currentDistanceFormat))"
        case .direct:
            //print(currenResult)
            currentAngelFormat.next()
            label0.text = "φ\u{2081} \(currenResult.lat2.deg(angleFormat: currentAngelFormat))"
            label1.text = "λ\u{2081} \(currenResult.lon2.deg(angleFormat: currentAngelFormat))"
            break
        }
    }
    @objc func changeData1Format() {
        if data1.text == "λ\u{2081}" {
            //print("lambda")
        } else {
            click()
            //print("distance")
            currentDistanceFormat.next()
            switch currentDistanceFormat {
            case .m:
                data1.text = "[m]"
            case .ft:
                data1.text = "[ft]"
            case .Nm:
                data1.text = "[Nm]"
            }
            label1.text = nil
            label0.text = nil
            numbers(enter)
        }
    }

    override func didReceiveMemoryWarning() {
        super.didReceiveMemoryWarning()
        // Dispose of any resources that can be recreated.
    }


}
