"
I am a queue with a fault, to show that a search finds it. I forget what is new once more after I have taken it. What a process puts into me between the two is gone.
"
Class {
	#name : 'DsDroppingQueue',
	#superclass : 'DsQueue',
	#category : 'Distributed-Interleavings-Tests',
	#package : 'Distributed-Interleavings-Tests'
}

{ #category : 'accessing' }
DsDroppingQueue >> takeAll [
	"An object can come before the assignment."

	| taken |
	taken := super takeAll.
	newest := nil.
	^ taken
]
