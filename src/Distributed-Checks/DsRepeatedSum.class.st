"
I add up the same four million numbers in each round. My numbers cost less to compute than to read, so that it does not pay to keep them. I am the case where a kept result loses.
"
Class {
	#name : 'DsRepeatedSum',
	#superclass : 'DsRounds',
	#instVars : [
		'sum'
	],
	#category : 'Distributed-Checks-Rounds',
	#package : 'Distributed-Checks',
	#tag : 'Rounds'
}

{ #category : 'comparing' }
DsRepeatedSum >> expected [
	"No program of Spark: a formula says it."

	^ { (4000000 * 4000001 / 2 + 4000000) }
]

{ #category : 'running' }
DsRepeatedSum >> next [

	sum := data sum
]

{ #category : 'running' }
DsRepeatedSum >> numbers [

	^ { sum }
]

{ #category : 'running' }
DsRepeatedSum >> prepare [

	sum := 0
]

{ #category : 'running' }
DsRepeatedSum >> source [

	^ (pool partition: (1 to: 4000000)) collect: [ :each | each + 1 ]
]
