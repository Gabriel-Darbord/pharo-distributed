"
I stand for the globals of the image when Fuel writes objects.

For each class it meets, Fuel asks whether the class is one of the globals, and the system dictionary goes through all of them to answer: some milliseconds, several times for each block. I look for the name of the class instead. Everything else goes to the real globals.

```smalltalk
(DsGlobals on: Smalltalk globals) includes: Point
```
"
Class {
	#name : 'DsGlobals',
	#superclass : 'Object',
	#instVars : [
		'globals'
	],
	#category : 'Distributed-Sending',
	#package : 'Distributed',
	#tag : 'Sending'
}

{ #category : 'instance creation' }
DsGlobals class >> on: aSystemDictionary [

	^ self new
		  setGlobals: aSystemDictionary;
		  yourself
]

{ #category : 'accessing' }
DsGlobals >> at: aKey ifAbsentPut: aBlock [

	^ globals at: aKey ifAbsentPut: aBlock
]

{ #category : 'reflective operations' }
DsGlobals >> doesNotUnderstand: aMessage [

	^ aMessage sendTo: globals
]

{ #category : 'testing' }
DsGlobals >> includes: aClass [

	^ (globals at: aClass name ifAbsent: [ nil ]) == aClass or: [ globals includes: aClass ]
]

{ #category : 'initialization' }
DsGlobals >> setGlobals: aSystemDictionary [

	globals := aSystemDictionary
]
